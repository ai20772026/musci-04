import assert from 'node:assert/strict'
import {createHash} from 'node:crypto'
import {createRequire} from 'node:module'
import test from 'node:test'

const require = createRequire(import.meta.url)
const plugin = require('../Plugins/bilibili/index.js')

function response(payload, url = 'https://api.bilibili.com/') {
  return {ok: true, status: 200, url, json: async () => payload}
}

function makeSource() {
  let source
  const imageKey = 'a'.repeat(32)
  const subKey = 'b'.repeat(32)
  const coda = {
    sources: {
      register(value) { source = value },
      error(code, message) { return Object.assign(new Error(message), {code}) },
    },
    crypto: {
      md5(value) { return createHash('md5').update(value).digest('hex') },
    },
    net: {
      async fetch(rawURL) {
        const url = new URL(rawURL)
        if (url.pathname === '/x/web-interface/nav') {
          return response({code: 0, data: {wbi_img: {
            img_url: `https://i/${imageKey}.png`,
            sub_url: `https://i/${subKey}.png`,
          }}}, url.href)
        }
        if (url.pathname === '/x/web-interface/wbi/search/type') {
          if (url.searchParams.get('search_type') === 'bili_user') {
            return response({code: 0, data: {
              numResults: 1,
              result: [{mid: 7, uname: '测试 UP', upic: '//i/avatar.jpg', sign: '简介', videos: 12}],
            }}, url.href)
          }
          return response({code: 0, data: {
            numResults: 2,
            result: [
              {bvid: 'BV1234567890', aid: 1, title: '多分P视频', author: 'UP', videos: 2},
              {bvid: 'BVabcdefghij', aid: 2, title: '单P视频', author: 'UP', videos: 1, cid: 201},
            ],
          }}, url.href)
        }
        if (url.pathname === '/x/web-interface/view') {
          return response({code: 0, data: {
            bvid: url.searchParams.get('bvid'),
            aid: 1,
            title: '多分P视频',
            owner: {name: 'UP'},
            pic: 'https://i/cover.jpg',
            pages: [
              {cid: 101, page: 1, part: '第一段', duration: 60},
              {cid: 102, page: 2, part: '第二段', duration: 90},
            ],
          }}, url.href)
        }
        if (url.pathname === '/x/web-interface/index/top/rcmd') {
          return response({code: 0, data: {item: [
            {bvid: 'BV1234567890', title: '推荐多分P视频', pic: '//i/recommend.jpg',
              videos: 2, owner: {mid: 8, name: '推荐 UP', face: '//i/owner.jpg'}},
          ]}}, url.href)
        }
        if (url.pathname === '/x/web-interface/popular') {
          return response({code: 0, data: {no_more: true, total: 1, list: [
            {bvid: 'BVabcdefghij', title: '热门单P视频', pic: '//i/popular.jpg',
              videos: 1, owner: {mid: 9, name: '热门 UP'}},
          ]}}, url.href)
        }
        if (url.pathname === '/x/web-interface/ranking/v2') {
          assert.equal(url.searchParams.get('rid'), '3')
          assert.equal(url.searchParams.get('type'), 'all')
          return response({code: 0, data: {list: [
            {bvid: 'BVabcdefghij', title: '音乐排行榜视频', pic: '//i/ranking.jpg',
              videos: 1, owner: {mid: 10, name: '榜单 UP'}},
            {bvid: 'BV1234567890', title: '下一首榜单视频', pic: '//i/ranking-next.jpg',
              videos: 1, owner: {mid: 11, name: '榜单 UP 2'}},
          ]}}, url.href)
        }
        if (url.pathname === '/x/space/acc/info') {
          return response({code: 0, data: {name: '测试 UP', face: '//i/avatar.jpg', sign: '简介'}}, url.href)
        }
        if (url.pathname === '/x/space/arc/search') {
          return response({code: 0, data: {list: {vlist: [
            {bvid: 'BV1234567890', aid: 1, title: '多分P视频', author: '测试 UP'},
          ]}}}, url.href)
        }
        if (url.hostname === 'www.bilibili.com') return response({}, url.href)
        throw new Error(`Unexpected request: ${url.href}`)
      },
    },
  }
  plugin.activate(coda)
  return source
}

test('video search expands multipart videos into consecutive searchable tracks', async () => {
  const source = makeSource()
  const search = source.capabilities['search@1'].searchSongs

  const first = await search('测试', 1, 0)
  const second = await search('测试', 1, 1)
  const third = await search('测试', 1, 2)

  assert.equal(first.items[0].data.page, 1)
  assert.equal(second.items[0].data.page, 2)
  assert.equal(second.items[0].data.cid, 102)
  assert.deepEqual(first.items[0].data.parts.map((part) => part.data.cid), [101, 102])
  assert.deepEqual(second.items[0].data.parts.map((part) => part.data.page), [1, 2])
  assert.equal(third.items[0].data.bvid, 'BVabcdefghij')
})

test('creator search is exposed through the artist category', async () => {
  const source = makeSource()
  const search = source.capabilities['search@1'].searchArtists
  const result = await search('测试', 20, 0)

  assert.equal(result.items.length, 1)
  assert.equal(result.items[0].id, '7')
  assert.equal(result.items[0].name, '测试 UP')
  assert.equal(result.items[0].coverUrl, 'https://i/avatar.jpg')
})

test('creator detail includes every part of its listed videos', async () => {
  const source = makeSource()
  const detail = await source.capabilities['catalog@1'].getArtistDetail({id: '7', name: '测试 UP'})

  assert.equal(detail.artist.name, '测试 UP')
  assert.deepEqual(detail.songs.map((song) => song.data.cid), [101, 102])
  assert.deepEqual(detail.songs[0].data.parts.map((part) => part.data.page), [1, 2])
})

test('recommendation and explore feeds expose playable video collections', async () => {
  const source = makeSource()
  const recommended = await source.capabilities['recommendations@1'].getRecommendedCollections(20)

  assert.equal(recommended[0].id, 'video:BV1234567890')
  assert.equal(recommended[0].title, '推荐多分P视频')
  assert.equal(recommended[0].trackCount, 2)

  const detail = await source.capabilities['catalog@1'].getPlaylistDetail(recommended[0])
  assert.deepEqual(detail.songs.map((song) => song.data.page), [1, 2])
  assert.deepEqual(detail.songs.map((song) => song.data.cid), [101, 102])

  const home = await source.capabilities['coda.home@1'].getHomeFeed()
  assert.equal(home.recommendedVideos[0].id, recommended[0].id)
  assert.equal(source.capabilities['coda.home@1'].blocks[0].slot, 'recommendedVideos')
  assert.deepEqual(source.capabilities['coda.home@1'].modules, ['recommendedVideos'])

  const shelves = await source.capabilities['explore@1'].getShelves()
  assert.deepEqual(shelves.map((shelf) => shelf.id), ['recommended', 'popular', 'music-ranking'])
  const popular = await source.capabilities['explore@1'].getSectionItems('popular', 0, 20)
  assert.equal(popular.items[0].id, 'video:BVabcdefghij')
  assert.equal(popular.hasMore, false)

  const ranking = await source.capabilities['explore@1'].getSectionItems('music-ranking', 0, 1)
  assert.equal(ranking.items[0].title, '音乐排行榜视频')
  assert.equal(ranking.items[0].id, 'video:BVabcdefghij')
  assert.equal(ranking.hasMore, true)
  const nextRankingPage = await source.capabilities['explore@1'].getSectionItems('music-ranking', 1, 1)
  assert.equal(nextRankingPage.items[0].title, '下一首榜单视频')
  assert.equal(nextRankingPage.hasMore, false)
})
