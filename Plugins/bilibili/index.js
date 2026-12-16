module.exports.activate = function (coda) {
  const API = 'https://api.bilibili.com';
  const PASSPORT = 'https://passport.bilibili.com';
  const PLAYBACK_HEADERS = {
    Referer: 'https://www.bilibili.com/',
    'User-Agent': 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Safari/537.36',
    'Accept-Encoding': 'identity',
  };

  function fail(code, message) {
    throw coda.sources.error(code, message);
  }

  function text(value) {
    return typeof value === 'string' ? value : value == null ? '' : String(value);
  }

  function integer(value) {
    const number = Number(value);
    return Number.isFinite(number) ? Math.trunc(number) : 0;
  }

  function safeUrl(value) {
    const raw = text(value);
    if (!raw) return undefined;
    return raw.startsWith('//') ? 'https:' + raw : raw;
  }

  function backupURLs(stream) {
    const backups = [];
    if (Array.isArray(stream.backupUrl)) backups.push.apply(backups, stream.backupUrl);
    if (Array.isArray(stream.backup_url)) backups.push.apply(backups, stream.backup_url);
    return Array.from(new Set(backups.map(safeUrl).filter(Boolean)));
  }

  function stripHtml(value) {
    return text(value).replace(/<[^>]*>/g, '');
  }

  function durationSeconds(value) {
    const parts = text(value).split(':').map(Number);
    if (!parts.length || parts.some((part) => !Number.isFinite(part))) return 0;
    return parts.reverse().reduce((total, part, index) => total + part * Math.pow(60, index), 0);
  }

  async function json(url, init) {
    const response = await coda.net.fetch(url, init);
    if (!response.ok) fail('network', 'Bilibili HTTP ' + response.status);
    const payload = await response.json();
    const code = integer(payload.code);
    if (code !== 0) {
      if (code === -101) fail('auth-required', '此内容需要登录哔哩哔哩账号');
      if (code === -403 || code === -10403) {
        fail('membership-required', text(payload.message || '此内容需要登录或会员权限'));
      }
      if (code === -404 || code === 62002 || code === 62004 || code === 62012) {
        fail('not-found', text(payload.message || '哔哩哔哩内容不存在或已失效'));
      }
      fail('network', text(payload.message || 'Bilibili 请求失败'));
    }
    return payload;
  }

  async function ensureSession() {
    const response = await coda.net.fetch('https://www.bilibili.com/', {
      headers: { Accept: 'text/html' },
      redirect: 'follow',
    });
    if (!response.ok) fail('network', '无法建立哔哩哔哩网页会话');
  }

  async function wbiSalt() {
    const response = await coda.net.fetch(API + '/x/web-interface/nav', {
      headers: { Referer: 'https://www.bilibili.com/' },
    });
    if (!response.ok) fail('network', '无法读取哔哩哔哩 WBI 参数');
    const payload = await response.json();
    const images = payload && payload.data && payload.data.wbi_img;
    const code = integer(payload.code);
    if (code !== 0 && !(code === -101 && images)) {
      fail('network', text(payload.message || '无法读取哔哩哔哩 WBI 参数'));
    }
    const keys = ['img_url', 'sub_url']
      .map((key) => images && images[key])
      .filter(Boolean)
      .map((url) => {
        const name = new URL(url).pathname.split('/').pop() || '';
        return name.split('.')[0];
      })
      .join('');
    if (keys.length !== 64) fail('network', '无法读取哔哩哔哩 WBI 参数');
    const mixin = [
      46,47,18,2,53,8,23,32,15,50,10,31,58,3,45,35,27,43,5,49,33,9,42,19,29,28,14,39,12,38,41,13,
      37,48,7,16,24,55,40,61,26,17,0,1,60,51,30,4,22,25,54,21,56,59,6,63,57,62,11,36,20,34,44,52,
    ];
    return mixin.slice(0, 32).map((index) => keys[index]).join('');
  }

  function rfc3986(value) {
    return encodeURIComponent(value).replace(/[!'()*]/g, (character) =>
      '%' + character.charCodeAt(0).toString(16).toUpperCase());
  }

  function signedSearchURL(keyword, type, page, limit, salt) {
    const fields = {
      search_type: type,
      keyword,
      page: String(Math.max(1, page)),
      pagesize: String(Math.min(50, Math.max(1, limit))),
      wts: String(Math.floor(Date.now() / 1000)),
    };
    const query = Object.keys(fields).sort()
      .map((key) => key + '=' + rfc3986(fields[key]))
      .join('&');
    const signature = coda.crypto.md5(query + salt, 'hex');
    return API + '/x/web-interface/wbi/search/type?' + query + '&w_rid=' + signature;
  }

  const videoSearchCache = new Map();
  const videoSearchPageSize = 20;
  const videoSearchCacheLifetime = 5 * 60 * 1000;

  function videoSearchState(keyword) {
    let state = videoSearchCache.get(keyword);
    if (state && Date.now() - state.createdAt < videoSearchCacheLifetime) {
      videoSearchCache.delete(keyword);
      videoSearchCache.set(keyword, state);
      return state;
    }
    state = { createdAt: Date.now(), items: [], nextPage: 1, total: 0, hasMore: true, inFlight: null };
    videoSearchCache.set(keyword, state);
    while (videoSearchCache.size > 12) videoSearchCache.delete(videoSearchCache.keys().next().value);
    return state;
  }

  async function mapConcurrent(items, concurrency, transform) {
    const mapped = new Array(items.length);
    let next = 0;
    const workers = Array.from({ length: Math.min(concurrency, items.length) }, async () => {
      while (next < items.length) {
        const index = next++;
        mapped[index] = await transform(items[index]);
      }
    });
    await Promise.all(workers);
    return mapped.flat();
  }

  async function expandVideoResult(item, force = false) {
    const firstPart = toSong(item);
    if (!firstPart) return [];
    if (!force && integer(item.videos) <= 1) return [firstPart];
    const video = await getVideo(text(item.bvid));
    return video.pages.length ? video.pages.map((page) => videoPageSong(video, page)) : [firstPart];
  }

  async function loadVideoSearchPage(state, keyword) {
    await ensureSession();
    const salt = await wbiSalt();
    const payload = await json(signedSearchURL(keyword, 'video', state.nextPage, videoSearchPageSize, salt), {
      headers: { Referer: 'https://search.bilibili.com/' },
    });
    const data = payload.data || {};
    const rows = Array.isArray(data.result) ? data.result.filter((item) => item && item.bvid) : [];
    state.items.push.apply(state.items, await mapConcurrent(rows, 4, (item) => expandVideoResult(item)));
    state.total = integer(data.numResults);
    state.hasMore = state.total > state.nextPage * videoSearchPageSize || rows.length >= videoSearchPageSize;
    state.nextPage += 1;
  }

  async function fillVideoSearch(state, keyword, targetCount) {
    while (state.items.length < targetCount && state.hasMore) {
      if (!state.inFlight) {
        const request = loadVideoSearchPage(state, keyword);
        state.inFlight = request;
        try {
          await request;
        } finally {
          if (state.inFlight === request) state.inFlight = null;
        }
      } else {
        await state.inFlight;
      }
    }
    return state;
  }

  async function searchCreators(keyword, limit, offset) {
    await ensureSession();
    const safeLimit = Math.min(50, Math.max(1, integer(limit) || 20));
    const safeOffset = Math.max(0, integer(offset));
    const page = Math.floor(safeOffset / safeLimit) + 1;
    const salt = await wbiSalt();
    const payload = await json(signedSearchURL(keyword, 'bili_user', page, safeLimit, salt), {
      headers: { Referer: 'https://search.bilibili.com/' },
    });
    const data = payload.data || {};
    const rows = Array.isArray(data.result) ? data.result : [];
    const items = rows.map((item) => ({
      id: text(integer(item.mid)),
      name: text(item.uname || item.name),
      coverUrl: safeUrl(item.upic || item.face),
      description: stripHtml(item.sign),
      songCount: integer(item.videos),
    })).filter((item) => item.id !== '0' && item.name);
    const total = integer(data.numResults);
    return { items, total, hasMore: safeOffset + items.length < total };
  }

  async function creatorDetail(artist) {
    const mid = text(artist.id);
    const profilePayload = await json(API + '/x/space/acc/info?mid=' + encodeURIComponent(mid), {
      headers: { Referer: 'https://space.bilibili.com/' + encodeURIComponent(mid) },
    });
    const profile = profilePayload.data || {};
    const videoPayload = await json(API + '/x/space/arc/search?mid=' + encodeURIComponent(mid)
      + '&pn=1&ps=20&order=pubdate', {
      headers: { Referer: 'https://space.bilibili.com/' + encodeURIComponent(mid) },
    });
    const list = videoPayload.data && videoPayload.data.list;
    const videos = list && Array.isArray(list.vlist) ? list.vlist : [];
    const songs = await mapConcurrent(videos, 4, (item) => expandVideoResult({
      ...item,
      author: item.author || profile.name,
      mid,
    }, true));
    return {
      artist: {
        id: mid,
        name: text(profile.name || artist.name),
        coverUrl: safeUrl(profile.face) || artist.coverUrl,
        description: stripHtml(profile.sign || artist.description),
        songCount: integer(profile.archive_count),
      },
      songs,
    };
  }

  function toSong(item) {
    const bvid = text(item.bvid);
    if (!bvid) return null;
    const upper = item.upper || {};
    const aid = integer(item.aid || item.id);
    const cid = integer(item.cid || (item.ugc && item.ugc.first_cid));
    const page = Math.max(1, integer(item.page) || 1);
    const author = text(item.author || upper.name || 'Bilibili');
    const authorID = text(item.mid || upper.mid || item.author);
    const durationMs = Math.round(durationSeconds(item.duration) * 1000);
    return {
      id: page === 1 ? bvid : bvid + ':p' + page,
      title: stripHtml(item.title),
      artists: [{ id: authorID, name: author }],
      album: { id: bvid, name: text(item.title) },
      durationMs,
      coverUrl: safeUrl(item.pic || item.cover || item.coverUrl),
      data: { bvid, aid, cid: cid || null, page, source: 'bilibili' },
    };
  }

  async function currentAccount() {
    const payload = await json(API + '/x/web-interface/nav');
    const data = payload.data || {};
    const userID = integer(data.mid);
    if (!data.isLogin || userID <= 0) fail('auth-required', '登录后才能查看哔哩哔哩收藏夹');
    return {
      userID: String(userID),
      nickname: text(data.uname),
      avatarUrl: safeUrl(data.face),
    };
  }

  async function favoriteFolderSongs(folderID) {
    const pageSize = 20;
    const maximumPages = 100;
    const songs = [];
    let page = 1;
    let hasMore = true;
    while (hasMore && page <= maximumPages) {
      const query = 'media_id=' + encodeURIComponent(folderID)
        + '&pn=' + page + '&ps=' + pageSize + '&order=mtime&type=0';
      const payload = await json(API + '/x/v3/fav/resource/list?' + query, {
        headers: { Referer: 'https://www.bilibili.com/' },
      });
      const data = payload.data || {};
      const medias = Array.isArray(data.medias) ? data.medias : [];
      songs.push.apply(songs, medias
        .filter((item) => item && integer(item.type || 2) === 2)
        .map(toSong)
        .filter(Boolean));
      hasMore = data.has_more === true || integer(data.has_more) === 1;
      if (hasMore && medias.length === 0) {
        fail('network', '哔哩哔哩收藏夹分页数据不完整');
      }
      page += 1;
    }
    if (hasMore) fail('network', '收藏夹过大，无法一次完整载入');
    return songs;
  }

  async function getVideo(bvid) {
    const payload = await json(API + '/x/web-interface/view?bvid=' + encodeURIComponent(bvid));
    const data = payload.data || {};
    const pages = Array.isArray(data.pages) ? data.pages : [];
    const normalizedPages = pages.map((item, index) => ({
      cid: integer(item.cid),
      page: integer(item.page) || index + 1,
      title: text(item.part || data.title),
      durationMs: integer(item.duration) * 1000,
      coverUrl: safeUrl(item.first_frame || data.pic),
    })).filter((item) => item.cid > 0);
    if (normalizedPages.length === 0 && integer(data.cid) > 0) {
      normalizedPages.push({
        cid: integer(data.cid),
        page: 1,
        title: text(data.title),
        durationMs: integer(data.duration) * 1000,
        coverUrl: safeUrl(data.pic),
      });
    }
    return {
      bvid,
      aid: integer(data.aid),
      title: text(data.title),
      uploader: text(data.owner && data.owner.name),
      coverUrl: safeUrl(data.pic),
      pages: normalizedPages,
    };
  }

  function videoPlaylist(item) {
    const bvid = text(item && item.bvid);
    const title = stripHtml(item && item.title);
    if (!bvid || !title) return null;
    const owner = item.owner || item.upper || {};
    return {
      id: 'video:' + bvid,
      title,
      coverUrl: safeUrl(item.pic || item.cover),
      trackCount: Math.max(1, integer(item.videos)),
      creatorName: text(owner.name || item.author),
      creatorAvatarUrl: safeUrl(owner.face || item.upic),
      type: 'playlist',
      subscribable: false,
      data: { bvid, kind: 'video' },
    };
  }

  async function recommendedVideoPlaylists(limit) {
    await ensureSession();
    const safeLimit = Math.min(20, Math.max(1, integer(limit) || 20));
    const payload = await json(API + '/x/web-interface/index/top/rcmd?ps=' + safeLimit + '&fresh_type=3', {
      headers: { Referer: 'https://www.bilibili.com/' },
    });
    const data = payload.data || {};
    const rows = Array.isArray(data.item) ? data.item : [];
    return rows.map(videoPlaylist).filter(Boolean);
  }

  async function popularVideoPlaylists(limit, offset) {
    await ensureSession();
    const safeLimit = Math.min(50, Math.max(1, integer(limit) || 20));
    const safeOffset = Math.max(0, integer(offset));
    const page = Math.floor(safeOffset / safeLimit) + 1;
    const payload = await json(API + '/x/web-interface/popular?ps=' + safeLimit + '&pn=' + page, {
      headers: { Referer: 'https://www.bilibili.com/' },
    });
    const data = payload.data || {};
    const rows = Array.isArray(data.list) ? data.list : [];
    const items = rows.map(videoPlaylist).filter(Boolean);
    return {
      items,
      total: integer(data.total),
      hasMore: data.no_more === false
        || (data.no_more != null && integer(data.no_more) === 0)
        || (data.no_more == null && rows.length === safeLimit),
    };
  }

  async function musicRankingVideoPlaylists(limit, offset) {
    await ensureSession();
    const safeLimit = Math.min(50, Math.max(1, integer(limit) || 20));
    const safeOffset = Math.max(0, integer(offset));
    const payload = await json(API + '/x/web-interface/ranking/v2?rid=3&type=all', {
        headers: { Referer: 'https://www.bilibili.com/' },
    });
    const data = payload.data || {};
    const rows = Array.isArray(data.list) ? data.list : [];
    const items = rows.slice(safeOffset, safeOffset + safeLimit).map(videoPlaylist).filter(Boolean);
    return {
        items,
        total: rows.length,
        hasMore: safeOffset + items.length < rows.length,
    };
  }

  function directVideoInput(value) {
    const input = text(value).trim();
    const idPattern = /^(BV[0-9a-z]{8,14})(?:\?p=(\d+))?$/i;
    const rawMatch = input.match(idPattern);
    if (rawMatch) return { bvid: rawMatch[1], page: integer(rawMatch[2]) };

    let url;
    try {
      url = new URL(/^https?:\/\//i.test(input) ? input : 'https://' + input);
    } catch (_) {
      return null;
    }
    const host = url.hostname.toLowerCase();
    if (host === 'b23.tv') {
      return { shortURL: url.toString(), page: Math.max(0, integer(url.searchParams.get('p'))) };
    }
    if (host !== 'bilibili.com' && !host.endsWith('.bilibili.com')) return null;
    const match = url.pathname.match(/\/video\/(BV[0-9a-z]{8,14})/i);
    if (!match) return null;
    return {
      bvid: match[1],
      page: Math.max(0, integer(url.searchParams.get('p'))),
    };
  }

  async function resolveDirectVideo(value) {
    const direct = directVideoInput(value);
    if (!direct) return null;
    if (direct.bvid) return direct;
    const response = await coda.net.fetch(direct.shortURL, {
      headers: { Referer: 'https://www.bilibili.com/' },
      redirect: 'follow',
    });
    if (!response.ok) fail('network', '无法解析哔哩哔哩短链接');
    const resolved = directVideoInput(response.url);
    if (!resolved || !resolved.bvid) fail('not-found', '短链接没有指向哔哩哔哩视频');
    return { bvid: resolved.bvid, page: resolved.page || direct.page };
  }

  function videoPageSong(video, page) {
    const parts = video.pages.map((item) => ({
      id: item.page === 1 ? video.bvid : video.bvid + ':p' + item.page,
      title: item.title,
      artists: [{name: video.uploader || 'Bilibili'}],
      album: {id: video.bvid, name: video.title},
      durationMs: item.durationMs,
      coverUrl: item.coverUrl || video.coverUrl,
      data: {
        bvid: video.bvid,
        aid: video.aid,
        cid: item.cid,
        page: item.page,
        source: 'bilibili',
      },
    }));
    const data = {
      bvid: video.bvid,
      aid: video.aid,
      cid: page.cid,
      page: page.page,
      source: 'bilibili',
      parts,
    };
    return {
      id: page.page === 1 ? video.bvid : video.bvid + ':p' + page.page,
      title: page.title,
      artists: [{ id: '', name: video.uploader || 'Bilibili' }],
      album: { id: video.bvid, name: video.title },
      durationMs: page.durationMs,
      coverUrl: page.coverUrl || video.coverUrl,
      data,
    };
  }

  function audioStreams(dash) {
    const streams = [];
    if (Array.isArray(dash.audio)) streams.push.apply(streams, dash.audio);
    if (dash.flac && dash.flac.audio) {
      if (Array.isArray(dash.flac.audio)) streams.push.apply(streams, dash.flac.audio);
      else streams.push(dash.flac.audio);
    }
    return streams.map((stream) => {
      const codec = text(stream.codecs).toLowerCase();
      return {
        id: integer(stream.id),
        codec,
        url: text(stream.baseUrl || stream.base_url),
        backupUrls: backupURLs(stream),
        bitrate: integer(stream.bandwidth),
      };
    }).filter((stream) => stream.url && (stream.codec.indexOf('mp4a') === 0 || stream.codec === 'flac'));
  }

  async function availableStreamUrl(stream) {
    const urls = Array.from(new Set([stream.url].concat(stream.backupUrls || []).map(safeUrl).filter(Boolean)))
      .slice(0, 4);
    const results = await Promise.all(urls.map(async (url, index) => {
      if (index > 0) await new Promise((resolve) => setTimeout(resolve, index * 140));
      try {
        const response = await coda.net.fetch(url, {
          headers: Object.assign({}, PLAYBACK_HEADERS, { Range: 'bytes=0-1' }),
          timeout: 8000,
          cookies: false,
        });
        return { url, status: response.status };
      } catch (error) {
        return { url, error: text(error && error.message) };
      }
    }));
    const working = results.find((result) => result.status === 206);
    if (working) return working.url;
    const status = results.find((result) => typeof result.status === 'number');
    if (status) fail('no-stream', '哔哩哔哩音频 CDN 返回 HTTP ' + status.status);
    fail('network', '无法连接哔哩哔哩音频 CDN');
  }

  function qualityForAudio(stream) {
    if (stream.codec === 'mp4') return 'standard';
    if (stream.codec === 'flac' || stream.id === 30251) return 'hires';
    if (stream.id === 30280) return 'exhigh';
    if (stream.id === 30232) return 'higher';
    if (stream.id === 30216) return 'standard';
    return null;
  }

  function streamTitle(stream) {
    if (stream.codec === 'mp4') return '兼容音质 · MP4';
    if (stream.codec === 'flac' || stream.id === 30251) return 'Hi-Res 无损 · FLAC';
    if (stream.id === 30280) return '高品质 · AAC';
    if (stream.id === 30232) return '标准 · AAC';
    if (stream.id === 30216) return '流畅 · AAC';
    return 'AAC';
  }

  function pageFromTrack(song, data) {
    const suffix = text(song.id).match(/:p(\d+)$/);
    return integer(data.page) || (suffix ? integer(suffix[1]) : 1);
  }

  async function songCoordinates(song) {
    const data = song.data || {};
    const id = text(data.bvid || song.id).replace(/:p\d+$/, '');
    const match = id.match(/BV[0-9a-z]{8,14}/i);
    if (!match) fail('not-found', '无法识别哔哩哔哩视频编号');
    const bvid = match[0];
    const page = pageFromTrack(song, data);
    const cid = integer(data.cid);
    if (cid > 0) return { bvid, cid };

    const video = await getVideo(bvid);
    const part = video.pages.find((item) => item.page === page) || video.pages[0];
    if (!part) fail('no-stream', '无法读取视频分P信息');
    return { bvid, cid: part.cid };
  }

  async function playData(song) {
    const coordinates = await songCoordinates(song);
    const query = [
      'bvid=' + encodeURIComponent(coordinates.bvid),
      'cid=' + encodeURIComponent(coordinates.cid),
      'qn=120',
      'voice_balance=1',
      'fnver=0',
      'fnval=4048',
      'fourk=1',
    ].join('&');
    const payload = await json(API + '/x/player/playurl?' + query, {
      headers: { Referer: 'https://www.bilibili.com/video/' + coordinates.bvid },
    });
    const data = payload.data || {};
    const dash = data.dash;
    if (dash) return { coordinates, streams: audioStreams(dash) };
    const progressive = Array.isArray(data.durl) ? data.durl[0] : null;
    if (progressive && text(progressive.url)) {
      return {
        coordinates,
        streams: [{
          id: 0,
          codec: 'mp4',
          url: text(progressive.url),
          backupUrls: backupURLs(progressive),
          bitrate: Math.round(integer(progressive.size) * 8000 / Math.max(1, integer(progressive.length))),
        }],
      };
    }
    fail('no-stream', '此视频没有可播放的音频流');
  }

  function qualityOptions(streams) {
    const seen = {};
    const options = [];
    for (const stream of streams) {
      const quality = qualityForAudio(stream);
      if (!quality || seen[quality]) continue;
      seen[quality] = true;
      options.push({
        quality,
        title: streamTitle(stream) + (stream.bitrate > 0
          ? ' · ' + Math.round(stream.bitrate / 1000) + ' kbps'
          : ''),
      });
    }
    const rank = { standard: 0, higher: 1, exhigh: 2, hires: 3 };
    return options.sort((left, right) => rank[right.quality] - rank[left.quality]);
  }

  function cookieString() {
    return coda.net.cookies.list('bilibili.com')
      .map((cookie) => cookie.name + '=' + cookie.value)
      .join('; ');
  }

  function setCookieString(value) {
    const parts = text(value).split(';').map((item) => item.trim()).filter(Boolean);
    for (const part of parts) {
      const equal = part.indexOf('=');
      if (equal < 1) continue;
      const name = part.slice(0, equal);
      const cookieValue = part.slice(equal + 1);
      coda.net.cookies.set({ name, value: cookieValue, domain: 'bilibili.com', path: '/' });
    }
  }

  coda.sources.register({
    id: 'bilibili',
    capabilities: {
      'search@1': {
        async searchSongs(keyword, limit, offset) {
          const query = text(keyword).trim();
          const safeLimit = Math.min(100, Math.max(1, integer(limit) || 20));
          const safeOffset = Math.max(0, integer(offset));
          if (!query) return { items: [], hasMore: false };

          const direct = await resolveDirectVideo(query);
          if (direct) {
            const video = await getVideo(direct.bvid);
            const pages = direct.page > 0
              ? video.pages.filter((item) => item.page === direct.page)
              : video.pages;
            const items = pages.slice(safeOffset, safeOffset + safeLimit)
              .map((item) => videoPageSong(video, item));
            return { items, total: pages.length, hasMore: safeOffset + items.length < pages.length };
          }

          const state = await fillVideoSearch(videoSearchState(query), query, safeOffset + safeLimit);
          const items = state.items.slice(safeOffset, safeOffset + safeLimit);
          const hasMore = state.hasMore || state.items.length > safeOffset + items.length;
          return {
            items,
            total: state.items.length + (hasMore ? 1 : 0),
            hasMore,
          };
        },
        async searchArtists(keyword, limit, offset) {
          const query = text(keyword).trim();
          if (!query) return { items: [], total: 0, hasMore: false };
          return searchCreators(query, limit, offset);
        },
        async suggestions(keyword, limit) {
          const query = text(keyword).trim();
          const safeLimit = Math.min(20, Math.max(1, integer(limit) || 10));
          if (!query) return [];
          const url = 'https://s.search.bilibili.com/main/suggest?term=' +
            encodeURIComponent(query) + '&main_ver=v1&func=suggest&suggest_type=accurate&sub_type=tag&tag_num=' +
            safeLimit;
          const payload = await json(url, { headers: { Referer: 'https://search.bilibili.com/' } });
          const tags = payload.result && Array.isArray(payload.result.tag) ? payload.result.tag : [];
          return tags.map((item) => text(item.value || item.term)).filter(Boolean).slice(0, safeLimit);
        },
      },
      'playback.audio@1': {
        timeoutMs: 30000,
        async qualityOptions(song) {
          const result = await playData(song);
          return qualityOptions(result.streams);
        },
        async getAudioSource(song, quality) {
          const result = await playData(song);
          const requested = quality === 'lossless' ? 'hires' : quality;
          const exact = result.streams
            .filter((stream) => qualityForAudio(stream) === requested)
            .sort((left, right) => right.bitrate - left.bitrate)[0];
          const compatible = result.streams
            .filter((stream) => stream.codec !== 'flac')
            .sort((left, right) => right.bitrate - left.bitrate)[0];
          const stream = exact || compatible;
          if (!stream) fail('no-stream', '此视频没有可播放的音频流');
          const actualQuality = qualityForAudio(stream) || 'standard';
          const source = {
            url: await availableStreamUrl(stream),
            quality: actualQuality,
            format: stream.codec === 'flac' ? 'flac' : stream.codec === 'mp4' ? 'mp4' : 'm4a',
            headers: PLAYBACK_HEADERS,
          };
          if (stream.bitrate > 0) source.bitrate = stream.bitrate;
          return source;
        },
      },
      'library@1': {
        playlistSectionTitle: '收藏歌单',
        timeoutMs: 60000,
        async getUserPlaylists() {
          const account = await currentAccount();
          const payload = await json(API + '/x/v3/fav/folder/created/list-all?up_mid=' +
            encodeURIComponent(account.userID), {
            headers: { Referer: 'https://www.bilibili.com/' },
          });
          const folders = payload.data && Array.isArray(payload.data.list) ? payload.data.list : [];
          return folders.map((folder) => {
            const folderID = integer(folder && (folder.id || folder.fid));
            if (folderID <= 0) return null;
            return {
              id: 'favfolder:' + folderID,
              title: text(folder.title || '收藏夹'),
              coverUrl: safeUrl(folder.cover || folder.coverUrl),
              trackCount: Math.max(0, integer(folder.media_count)),
              creatorName: account.nickname,
              creatorAvatarUrl: account.avatarUrl,
              ownerId: account.userID,
              isOwned: true,
              type: 'playlist',
              data: {
                folderId: String(folderID),
                description: text(folder.intro),
              },
            };
          }).filter(Boolean);
        },
      },
      'catalog@1': {
        timeoutMs: 60000,
        async getArtistDetail(artist) {
          return creatorDetail(artist);
        },
        async getPlaylistDetail(playlist) {
          const data = playlist.data || {};
          const bvid = text(data.bvid || text(playlist.id).replace(/^video:/, ''));
          if (bvid && (data.kind === 'video' || text(playlist.id).startsWith('video:'))) {
            const video = await getVideo(bvid);
            const songs = video.pages.map((page) => videoPageSong(video, page));
            return {
              playlist: {
                id: 'video:' + bvid,
                title: video.title,
                coverUrl: video.coverUrl,
                trackCount: songs.length,
                ownerId: '',
                isOwned: false,
                type: 'playlist',
                data: { bvid, kind: 'video' },
              },
              songs,
              isOwned: false,
            };
          }
          const folderID = integer(data.folderId ||
            text(playlist.id).replace(/^favfolder:/, ''));
          if (folderID <= 0) fail('not-found', '哔哩哔哩收藏夹编号无效');
          const songs = await favoriteFolderSongs(String(folderID));
          const description = text(data.description);
          return {
            playlist: {
              id: text(playlist.id) || 'favfolder:' + folderID,
              title: text(playlist.title || '收藏夹'),
              coverUrl: safeUrl(playlist.coverUrl),
              trackCount: Math.max(0, integer(playlist.trackCount)) || songs.length,
              description,
              ownerId: text(playlist.ownerId || data.ownerId),
              isOwned: true,
              type: 'playlist',
              data: { folderId: String(folderID), description },
            },
            songs,
            isOwned: true,
          };
        },
      },
      'recommendations@1': {
        async getRecommendedCollections(limit) {
          return await recommendedVideoPlaylists(limit);
        },
      },
      'coda.home@1': {
        blocks: [
          { slot: 'recommendedVideos', title: '推荐视频', layout: 'playlists' },
        ],
        modules: ['recommendedVideos'],
        async getHomeFeed() {
          return {
            recommendedVideos: await recommendedVideoPlaylists(20),
          };
        },
      },
      'explore@1': {
        shelves: [
          { id: 'recommended', title: '推荐视频', tier: 'recommended' },
          { id: 'popular', title: '热门视频', tier: 'popular' },
          { id: 'music-ranking', title: '音乐排行榜', tier: 'curated' },
        ],
        async getShelves() {
          return [
            { id: 'recommended', title: '推荐视频', tier: 'recommended' },
            { id: 'popular', title: '热门视频', tier: 'popular' },
            { id: 'music-ranking', title: '音乐排行榜', tier: 'curated' },
          ];
        },
        async getSectionItems(sectionID, offset, limit) {
          if (sectionID === 'recommended') {
            const items = integer(offset) === 0 ? await recommendedVideoPlaylists(limit) : [];
            return { items, hasMore: false };
          }
          if (sectionID === 'popular') {
            return popularVideoPlaylists(limit, offset);
          }
          if (sectionID === 'music-ranking') {
            return musicRankingVideoPlaylists(limit, offset);
          }
          fail('not-found', '哔哩哔哩探索分类不存在');
        },
      },
      'auth@1': {
        async createQr() {
          const payload = await json(PASSPORT + '/x/passport-login/web/qrcode/generate');
          const data = payload.data || {};
          if (!data.qrcode_key || !data.url) fail('network', '无法创建 Bilibili 登录二维码');
          return { key: data.qrcode_key, url: data.url, prompt: '请使用哔哩哔哩 App 扫码并确认' };
        },
        async checkLogin(key) {
          const payload = await json(PASSPORT + '/x/passport-login/web/qrcode/poll?qrcode_key=' + encodeURIComponent(key));
          const code = integer(payload.data && payload.data.code);
          if (code === 86101) return { status: 'waiting' };
          if (code === 86090) return { status: 'scanned' };
          if (code === 86038) return { status: 'expired' };
          if (code !== 0) return { status: 'error', message: text(payload.data && payload.data.message) };
          const profile = await json(API + '/x/web-interface/nav');
          const data = profile.data || {};
          if (!data.isLogin || !data.mid) fail('auth-required', 'Bilibili 登录未完成');
          const cookie = cookieString();
          if (!cookie) fail('auth-required', 'Bilibili 登录 Cookie 未返回');
          return {
            status: 'confirmed',
            nickname: text(data.uname),
            credentials: { userid: String(data.mid), cookie },
          };
        },
        async restoreSession(credentials) {
          setCookieString(credentials.cookie);
        },
        async getProfile(credentials) {
          if (credentials.cookie) setCookieString(credentials.cookie);
          const account = await currentAccount();
          return { userId: account.userID, nickname: account.nickname, avatarUrl: account.avatarUrl };
        },
        async validate(credentials) {
          if (credentials.cookie) setCookieString(credentials.cookie);
          const payload = await json(API + '/x/web-interface/nav');
          return payload.data && payload.data.isLogin ? 'valid' : 'invalid';
        },
        async logout() {
          coda.net.cookies.clear();
        },
      },
    },
  });
};
