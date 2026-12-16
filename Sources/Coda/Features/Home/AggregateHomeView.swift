import SwiftUI
#if os(macOS)
import CoreGraphics
#endif

/// Non-playlist recommendations of enabled platforms.
struct AggregateHomeView: View {
    private var phoneLayout = PhonePageLayout()
    @Environment(\.openDestination) private var openDestination
    @ObservedObject private var mode = AggregateMode.shared
    @StateObject private var model = AggregateHomeModel.shared

    private var providers: [MusicProvider] {
        AppPlatformRegistry.musicProviders(intersecting: mode.recommendationProviders)
    }

    #if os(iOS)
    private var bilibiliPlatform: MusicProvider? {
        AppPlatformRegistry.musicProviders(intersecting: mode.discoveryProviders)
            .first { $0.rawValue == "bilibili" }
    }
    #endif

    private var providerKey: String {
        providers.map {
            "\($0.rawValue):\(mode.isEnabled($0) ? mode.userID(of: $0) ?? "" : "")"
        }.joined(separator: "|")
    }

    /// The liked library arrives after the page; similar songs wait for it.
    private var likedKey: String {
        providers.map { "\($0.rawValue):\(mode.likedIDs(of: $0).isEmpty)" }.joined(separator: "|")
    }

    var body: some View {
        let features = model.featureCards
        #if os(iOS)
        let bilibiliPlatform = self.bilibiliPlatform
        #else
        let bilibiliPlatform: MusicProvider? = nil
        #endif
        ScenePreservingScrollView {
            // The title stays outside the lazy stack: once unloaded it could no
            // longer report that it has scrolled away.
            VStack(alignment: .leading, spacing: HomeLayout.sectionSpacing) {
                AppTabRootTitleHeader(pageGapBelow: HomeLayout.sectionSpacing + 8)
                LazyVStack(alignment: .leading, spacing: HomeLayout.sectionSpacing) {
                    if providers.isEmpty && bilibiliPlatform == nil {
                        emptyPage
                    } else {
                        AggregateFeaturedRow(
                            features: features,
                            homes: model.homes.filter { providers.contains($0.provider) },
                            bilibiliPlatform: bilibiliPlatform
                        )
                            .pageHeaderTopPadding(8)
                    }
                    PlayerClearanceSpacer()
                }
            }
            .pageHeaderTopPadding(phoneLayout.contentInset - 8)
            .appTabRootTitleLift(pageTopPadding: phoneLayout.contentInset - 8)
            .padding(.bottom, phoneLayout.contentInset - 8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .environment(\.denseTrackRows, true)
        // CUSTOM: coda02-port
        .coda02PageBackgroundStyle()
        .appTabRootNavigationTitle(String(localized: "推荐"))
        .task(id: likedKey) {
            for home in model.homes where providers.contains(home.provider) {
                await home.loadSuggestions(force: false)
            }
        }
        .onChange(of: mode.discoveryProviders) { _ in model.sync() }
        .panelRefresh(key: "aggregate-home:\(providerKey)") { force in
            async let library: Void = mode.refresh(force: force)
            await model.load(force: force)
            await library
        }
    }

    private var emptyPage: some View {
        VStack(spacing: Theme.Spacing.component) {
            EmptyStateView(icon: "sparkles", title: "暂无非歌单类推荐",
                           subtitle: "歌单、榜单和视频推荐已移至探索页。接入支持歌曲推荐、连续推荐、新碟或推荐歌手的平台后，这里会自动显示对应功能")
            #if os(macOS)
            Button("前往账号管理") { openDestination(.accountManagement) }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accent)
            #endif
        }
        .frame(maxWidth: .infinity, minHeight: 360)
    }
}

/// 「专属精选推荐」: one row of tall cards across all platforms.
private struct AggregateFeaturedRow: View {
    private struct ProviderFeatures: Identifiable {
        let home: AggregateProviderHome
        let features: [AggregateFeature]
        var id: String { home.id }
    }

    private let groups: [ProviderFeatures]
    private let bilibiliPlatform: MusicProvider?
    private var phoneLayout = PhonePageLayout()

    init(features: [AggregateFeature], homes: [AggregateProviderHome], bilibiliPlatform: MusicProvider?) {
        self.bilibiliPlatform = bilibiliPlatform
        groups = homes.filter { $0.provider != bilibiliPlatform }.map { home in
            ProviderFeatures(home: home, features: features.filter { $0.provider == home.provider })
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.control) {
            Text("专属精选推荐")
                .font(Theme.Typography.sectionTitle.bold())
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: Theme.Spacing.control) {
                ForEach(groups) { group in
                    AggregateProviderFeatureCard(home: group.home, features: group.features)
                }
                #if os(iOS)
                if let bilibiliPlatform {
                    BilibiliAggregateFeatureCard(provider: bilibiliPlatform)
                }
                #endif
            }
        }
        .padding(.horizontal, phoneLayout.contentInset)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("aggregateFeaturedRow")
    }
}

#if os(iOS)
private struct BilibiliAggregateFeatureCard: View {
    private struct Option: Identifiable {
        let title: String
        let icon: String
        var id: String { title }
    }

    let provider: MusicProvider

    private let options = [
        Option(title: "每日音乐推荐", icon: "sun.max.fill"),
        Option(title: "宝藏音乐推荐", icon: "sparkles"),
        Option(title: "热门歌曲", icon: "flame.fill"),
        Option(title: "宝藏神曲", icon: "music.note"),
        Option(title: "音乐合集", icon: "square.stack.fill"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.control) {
            Text(provider.name)
                .font(Theme.Typography.cardTitle)
                .lineLimit(1)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())],
                      spacing: Theme.Spacing.small) {
                ForEach(options) { option in
                    NavigationLink(value: Destination.searchKind(SearchKindRoute(
                        query: option.title, kind: .songs, source: .platform(provider)
                    ))) {
                        VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                            Image(systemName: option.icon)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.white)
                            Text(option.title)
                                .font(Theme.Typography.caption.weight(.medium))
                                .foregroundStyle(.white)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }
                        .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
                        .padding(.horizontal, Theme.Spacing.small)
                        .background(.white.opacity(0.16),
                                    in: RoundedRectangle(cornerRadius: Theme.Radius.standard))
                        .overlay {
                            RoundedRectangle(cornerRadius: Theme.Radius.standard)
                                .strokeBorder(.white.opacity(0.16), lineWidth: 0.5)
                        }
                        .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.standard))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("哔哩哔哩，\(option.title)")
                }
            }
        }
        .padding(Theme.Spacing.component)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .foregroundStyle(.white)
        .background {
            GeometryReader { proxy in
                MusicAccountCardBackground(style: .flowing(provider), size: proxy.size)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.cover, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.cover, style: .continuous)
                .strokeBorder(.white.opacity(0.28), lineWidth: 0.5)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("aggregate-feature-provider-bilibili")
    }
}
#endif

// CUSTOM: coda02-port
private struct Coda02AggregateFeatureOption: View {
    let feature: AggregateFeature
    @Environment(\.openDestination) private var openDestination
    private let player = PlayerService.shared

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                Text(feature.headline)
                    .font(Theme.Typography.caption.weight(.medium))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .padding(.horizontal, Theme.Spacing.small)
            .background(.white.opacity(0.16),
                        in: RoundedRectangle(cornerRadius: Theme.Radius.standard))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.standard)
                    .strokeBorder(.white.opacity(0.16), lineWidth: 0.5)
            }
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.standard))
        }
        .buttonStyle(.plain)
        .contextMenu {
            if canPlay {
                Button("播放", systemImage: "play.fill", action: play)
            }
        }
        .accessibilityLabel("\(feature.provider.name)，\(feature.headline)")
    }

    private var icon: String {
        switch feature.action {
        case .fm: return "waveform"
        case .qqScene: return "sparkles"
        case .qishuiScene(_): return "wand.and.stars"
        case .heartbeat: return "heart"
        case .similarArtists: return "person.2"
        case .open(.daily): return "sun.max.fill"
        case .open(.radarPlaylist): return "dot.radiowaves.left.and.right"
        case .open(.aggregate(.radars)): return "dot.radiowaves.left.and.right"
        case .open(.playlist): return "music.note.list"
        case .open(.bilibili): return "square.grid.2x2.fill"
        case .open(.providerRecommendedArtists): return "person.2"
        default: return "sparkles"
        }
    }

    private var canPlay: Bool {
        switch feature.action {
        case .fm, .qqScene, .qishuiScene(_), .heartbeat:
            return true
        case .open(.aggregate(.daily)):
            return !feature.tracks.isEmpty
        case .open(.playlist), .open(.radarPlaylist):
            return true
        case .open, .similarArtists:
            return false
        }
    }

    private func open() {
        switch feature.action {
        case .open(let destination): openDestination(destination)
        default: play()
        }
    }

    private func play() {
        switch feature.action {
        case .fm(let provider): player.startFM(provider: provider)
        case .qqScene: player.startFM(provider: feature.provider, qqScene: .guessYouLike)
        case .qishuiScene(let scene): player.playQishuiScene(scene)
        case .heartbeat: startHeartbeat(provider: feature.provider)
        case .similarArtists:
            guard let track = player.currentTrack, track.provider == feature.provider,
                  let artist = track.artists.first, artist.id > 0 else {
                ToastCenter.shared.show(String(localized: "播放该平台歌曲后可查看相似艺人"))
                return
            }
            openDestination(.artistSection(artist.id, .similar))
        case .open:
            if !feature.tracks.isEmpty {
                player.play(tracks: feature.tracks, source: .none)
            } else if let id = feature.playlistID {
                player.play(context: .playlist(id: id, name: feature.headline))
            }
        }
    }

    private func startHeartbeat(provider: MusicProvider) {
        let mode = AggregateMode.shared
        guard let playlist = mode.likedPlaylist(of: provider),
              let seed = mode.likedIDs(of: provider).randomElement() else {
            ToastCenter.shared.show(String(localized: "先收藏一些歌曲吧"))
            return
        }
        Task {
            do {
                let tracks = try await MusicProviderContext.scope(provider) {
                    try await MusicLibrary.intelligenceList(songID: seed, playlistID: playlist.id)
                }
                guard !tracks.isEmpty else {
                    ToastCenter.shared.show(String(localized: "智能推荐暂时不可用"))
                    return
                }
                player.play(tracks: tracks, source: .playlist(playlist.id), context: .heartbeat)
                ToastCenter.shared.show(String(localized: "已开启智能推荐"))
            } catch {
                ToastCenter.shared.show(error.localizedDescription)
            }
        }
    }
}

private struct AggregateProviderFeatureCard: View {
    let home: AggregateProviderHome
    let features: [AggregateFeature]

    private var provider: MusicProvider { home.provider }

    // CUSTOM: coda02-port
    private var options: [AggregateFeature] {
        var result = features
        if provider.homeModules.contains(.scenes), provider.platform is any PlatformQishuiFeed {
            result.removeAll {
                if case .qishuiScene(_) = $0.action { return true }
                return false
            }
            result.append(contentsOf: QishuiListeningScene.preferences.map { scene in
                AggregateFeature(id: "scene:\(provider.rawValue):\(scene.id)", provider: provider,
                                 headline: scene.title, caption: String(localized: "听歌模式"),
                                 detail: provider.name, action: .qishuiScene(scene))
            })
            result.append(AggregateFeature(
                id: "other-scenes:\(provider.rawValue)", provider: provider,
                headline: String(localized: "其他模式"), caption: String(localized: "更多听歌模式"),
                detail: provider.name, action: .open(.aggregate(.qishuiModes(provider)))))
        }
        func addShortcut(_ id: String, _ headline: String, _ action: AggregateFeatureAction,
                         caption: String = String(localized: "平台推荐")) {
            let featureID = "\(id):\(provider.rawValue)"
            guard !result.contains(where: { $0.id == id || $0.id == featureID }) else { return }
            result.append(AggregateFeature(
                id: featureID, provider: provider, headline: headline,
                caption: caption, detail: provider.name, action: action))
        }
        func addDiscoveryShortcut(_ id: String, _ headline: String, slotName: String,
                                  caption: String = String(localized: "平台推荐")) {
            let slot = HomeDiscoverySlot(slotName)
            guard provider.homeFeedBlock(slot) != nil, provider.showsSongRows(slot) else { return }
            addShortcut(id, headline, .open(.aggregate(.discovery(provider, slot))), caption: caption)
        }
        if home.isSignedIn, provider.supports(.dailySongs) {
            addShortcut("daily:\(home.id)", home.dailyTitle, .open(.aggregate(.daily(provider))),
                        caption: String(localized: "每日精选"))
        }
        if home.isSignedIn {
            switch provider.homeContinuousMix {
            case .personalFM:
                addShortcut("fm:\(home.id)", provider.homeContinuousMixTitle, .fm(provider))
            case .guessYouLike:
                addShortcut("fm:\(home.id)", provider.homeContinuousMixTitle, .qqScene)
            case .scenes, nil:
                break
            }
        }
        if home.isSignedIn, provider.supports(.intelligenceList) {
            addShortcut("intelligence:\(home.id)", String(localized: "智能推荐"), .heartbeat)
        }
        if home.isSignedIn, provider.supports(.personalizedSuggestions) {
            addShortcut("similar:\(home.id)", String(localized: "相似歌曲"),
                        .open(.aggregate(.liked(provider))), caption: String(localized: "根据喜爱的歌曲推荐"))
        }
        if home.isSignedIn, provider.supports(.similarArtists) {
            addShortcut("similar-artists:\(home.id)", String(localized: "相似艺人"), .similarArtists,
                        caption: String(localized: "基于当前播放"))
        }
        if provider.supports(.recommendedSongs) {
            addShortcut("recommended-songs:\(home.id)", String(localized: "推荐歌曲"),
                        .open(.aggregate(.recommendedSongs(provider))))
        }
        if provider.supports(.newAlbums) {
            addShortcut("new-albums:\(home.id)", String(localized: "新碟上架"),
                        .open(.aggregate(.albums(provider))))
        }
        if provider.supports(.topArtists) {
            addShortcut("top-artists:\(home.id)", String(localized: "推荐歌手"),
                        .open(.aggregate(.artists(provider))))
        }
        for slot in provider.homeDiscoverySlots
            where provider.showsSongRows(slot) && (home.isSignedIn || !provider.homeRequiresLogin(slot)) {
            addDiscoveryShortcut("discovery-\(slot.rawValue)", provider.homeTitle(for: slot),
                                 slotName: slot.rawValue)
        }
        if provider == .bodian {
            for slot in provider.homeDiscoverySlots {
                guard let headline = bodianHeadline(for: slot),
                      home.isSignedIn || !provider.homeRequiresLogin(slot) else { continue }
                addShortcut("bodian-discovery-\(slot.rawValue)", headline,
                            .open(bodianDestination(for: slot, headline: headline)))
            }
            if home.isSignedIn, provider.supports(.personalizedSuggestions) {
                let liked = AggregateMode.shared.playlists(of: provider).first(where: \.isLikedSongsList)
                let destination: Destination
                if let liked {
                    destination = .playlist(liked.id)
                } else {
                    destination = .aggregate(.liked(provider))
                }
                addShortcut("bodian-liked:\(home.id)", "我的喜欢", .open(destination))
            }
            if home.isSignedIn, provider.supports(.personalFM) {
                addShortcut("bodian-ai-dj:\(home.id)", "AI DJ", .fm(provider))
            }
            if let radio = provider.homeDiscoverySlots.first(where: { $0.rawValue == "radios" }) {
                addShortcut("bodian-radio:\(home.id)", "沉浸电台",
                            .open(.aggregate(.discovery(provider, radio))))
            }
            return orderedBodianOptions(result)
        }
        return result
    }

    private func bodianHeadline(for slot: HomeDiscoverySlot) -> String? {
        let value = "\(slot.rawValue) \(provider.homeTitle(for: slot))".lowercased()
        switch slot.rawValue {
        case "personalPlaylists": return "私人推荐"
        case "encounterSongs": return "热歌熟悉"
        case "similarSongs": return "新鲜探索"
        case "radios": return "沉浸电台"
        default: break
        }
        if value.contains("潮歌日推") || value.contains("潮趣日推") || value.contains("daily") { return "潮歌日推" }
        if value.contains("沉浸电台") || value.contains("immersive") || value.contains("radio") { return "沉浸电台" }
        if value.contains("热歌熟悉") || value.contains("familiar") { return "热歌熟悉" }
        if value.contains("新鲜探索") || value.contains("fresh") { return "新鲜探索" }
        if value.contains("我的喜欢") || value.contains("心动收藏") || value.contains("liked") { return "我的喜欢" }
        if value.contains("私人推荐") || value.contains("心流智能推荐") || value.contains("personal") { return "私人推荐" }
        return nil
    }

    private func bodianDestination(for slot: HomeDiscoverySlot, headline: String) -> Destination {
        if !provider.showsSongRows(slot),
           let shelf = (provider.platform as? any PlatformExplore)?.exploreShelves.first(where: {
               $0.feed.id == slot.rawValue || $0.title == headline
           }) {
            return .providerPlaylistCategory(provider, headline, shelf.feed)
        }
        return .aggregate(.discovery(provider, slot))
    }

    private func orderedBodianOptions(_ features: [AggregateFeature]) -> [AggregateFeature] {
        let titles = ["私人推荐", "热歌熟悉", "新鲜探索", "我的喜欢", "潮歌日推", "AI DJ", "沉浸电台"]
        var firstByTitle: [String: AggregateFeature] = [:]
        for feature in features {
            let title: String?
            switch feature.action {
            case .fm:
                title = "AI DJ"
            case .open(.aggregate(.daily)):
                title = "潮歌日推"
            case .open(.aggregate(.liked)):
                title = "我的喜欢"
            case .open(.playlist):
                title = feature.headline == "我的喜欢" ? "我的喜欢" : nil
            case .open(.aggregate(.discovery(_, let slot))):
                title = bodianHeadline(for: slot)
            default:
                title = titles.contains(feature.headline) ? feature.headline : nil
            }
            guard let title, firstByTitle[title] == nil else { continue }
            firstByTitle[title] = AggregateFeature(
                id: feature.id, provider: feature.provider, headline: title,
                caption: feature.caption, detail: feature.detail,
                action: feature.action, tracks: feature.tracks
            )
        }
        return titles.compactMap { firstByTitle[$0] }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.control) {
            HStack {
                Text(provider.name)
                    .font(Theme.Typography.cardTitle)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            if options.isEmpty {
                VStack(spacing: Theme.Spacing.small) {
                    ForEach(0..<4, id: \.self) { _ in
                        SkeletonView(cornerRadius: Theme.Radius.standard)
                            .frame(height: 44)
                    }
                }
                .accessibilityLabel("正在加载推荐")
            } else {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())],
                          spacing: Theme.Spacing.small) {
                    ForEach(options) { feature in
                        Coda02AggregateFeatureOption(feature: feature)
                    }
                }
            }
        }
        .padding(Theme.Spacing.component)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .foregroundStyle(.white)
        .background {
            GeometryReader { proxy in
                MusicAccountCardBackground(style: .flowing(provider), size: proxy.size)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.cover, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.cover, style: .continuous)
                .strokeBorder(.white.opacity(0.28), lineWidth: 0.5)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("aggregate-feature-provider-\(provider.rawValue)")
    }
}

/// The platform's mark before the usual section header.
struct AggregateSectionHeader: View {
    let provider: MusicProvider
    let title: String
    var action: (() -> Void)?

    var body: some View {
        HStack(spacing: Theme.Spacing.small) {
            PlatformMark(provider: provider, size: 24)
            SectionHeader(title: LocalizedStringKey(title), action: action)
        }
        .frame(maxWidth: .infinity, minHeight: HomeLayout.songHeaderHeight, alignment: .leading)
        .padding(.horizontal, Theme.Layout.contentInset)
        .aboveHorizontalScroller()
    }
}

enum AggregatePage: Hashable {
    case daily(MusicProvider), recommendedSongs(MusicProvider), liked(MusicProvider)
    case radars(MusicProvider), qishuiModes(MusicProvider)
    case discovery(MusicProvider, HomeDiscoverySlot)
    case albums(MusicProvider), artists(MusicProvider)

    var provider: MusicProvider {
        switch self {
        case .daily(let provider), .recommendedSongs(let provider), .liked(let provider),
             .radars(let provider), .qishuiModes(let provider),
             .discovery(let provider, _),
             .albums(let provider), .artists(let provider): return provider
        }
    }

    var title: String {
        switch self {
        case .daily(let provider): return AggregateProviderHome.dailyTitle(of: provider)
        case .recommendedSongs: return String(localized: "推荐歌曲")
        case .liked: return String(localized: "根据你喜爱的歌曲推荐")
        case .radars: return String(localized: "雷达歌单")
        case .qishuiModes: return String(localized: "其他模式")
        case .discovery(let provider, let slot): return provider.homeTitle(for: slot)
        case .albums: return String(localized: "新碟上架")
        case .artists: return String(localized: "推荐歌手")
        }
    }
}

/// The full content of one section of the aggregated home page: songs as a
/// playlist page, anything else as a grid.
struct AggregatePageView: View {
    let page: AggregatePage
    @ObservedObject private var model = AggregateHomeModel.shared
    @State private var qishuiModeStyleSeed = Int.random(in: 0..<112)
    #if os(macOS)
    @State private var qishuiModeIcons: [String: CGImage] = ListeningModeIcons.cachedThumbnails ?? [:]
    #endif

    private var home: AggregateProviderHome? { model.home(of: page.provider) }

    private var songs: [Track]? {
        switch page {
        case .daily: return home?.daily ?? []
        case .recommendedSongs: return home?.recommendedSongs ?? []
        case .liked: return home?.suggestions.likedTracks ?? []
        case .discovery(let provider, let slot):
            guard provider.showsSongRows(slot) else { return nil }
            if case .songs(let tracks) = home?.discovery.contents[slot] { return tracks }
            return []
        case .radars, .qishuiModes, .albums, .artists: return nil
        }
    }

    var body: some View {
        Group {
            if let songs {
                AggregateSongsPage(page: page, home: home, tracks: songs)
            } else if case .qishuiModes = page {
                qishuiModes
            } else {
                grid
            }
        }
        .background {
            FlowingPalettePageBackground(
                palette: page.provider.palette,
                paletteKey: page.provider.flowingPaletteKey
            )
        }
        .panelRefresh(key: "aggregate-page:\(page):\(home?.id ?? "")") { force in
            model.sync()
            if case .recommendedSongs = page {
                await home?.loadRecommendedSongs(force: force)
            } else {
                await home?.load(force: force)
            }
        }
    }

    private var qishuiModes: some View {
        let scenes = home?.scenes.filter { scene in
            !QishuiListeningScene.preferences.contains(where: { $0.id == scene.id })
        } ?? []
        return ScenePreservingScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.component) {
                HStack(spacing: Theme.Spacing.control) {
                    PlatformMark(provider: page.provider, size: 32)
                    Text(page.title).font(Theme.Typography.detailTitle).lineLimit(1)
                }
                .padding(.horizontal, Theme.Layout.contentInset)
                if let error = home?.scenesError, home?.scenes.isEmpty != false {
                    ErrorStateView(message: error) {
                        Task { await home?.load(force: true) }
                    }
                    .padding(.horizontal, Theme.Layout.contentInset)
                } else if scenes.isEmpty {
                    EmptyStateView(icon: "waveform", title: "暂无其他听歌模式")
                        .frame(minHeight: 220)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: ListeningModeCard.side))],
                              alignment: .leading, spacing: Theme.Spacing.small) {
                        ForEach(scenes) { scene in
                            ListeningModeCard(
                                title: scene.title,
                                mode: qishuiModeStyleKey(for: scene),
                                icon: qishuiModeIcon(for: scene.mode),
                                status: .idle
                            ) {
                                PlayerService.shared.playQishuiScene(scene)
                            }
                        }
                    }
                }
                PlayerClearanceSpacer()
            }
            .padding(.top, Theme.Layout.contentInset)
        }
        .navigationTitle(page.title)
        #if os(macOS)
        .task {
            guard qishuiModeIcons.isEmpty else { return }
            let icons = await ListeningModeIcons.loadThumbnails()
            if !Task.isCancelled { qishuiModeIcons = icons }
        }
        #endif
    }

    private func qishuiModeIcon(for mode: String) -> Image {
        #if os(macOS)
        return ListeningModeIcons.image(for: mode, in: qishuiModeIcons)
        #else
        return ListeningModeIcons.image(for: mode)
        #endif
    }

    private func qishuiModeStyleKey(for scene: QishuiListeningScene) -> String {
        let modeHash = (scene.mode + scene.title).utf8.reduce(0) { ($0 &* 31 &+ Int($1)) & 0xFFFF }
        return "random-\((modeHash + qishuiModeStyleSeed) % 112)"
    }

    private var grid: some View {
        ScenePreservingScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.component) {
                HStack(spacing: Theme.Spacing.control) {
                    PlatformMark(provider: page.provider, size: 32)
                    Text(page.title).font(Theme.Typography.detailTitle).lineLimit(1)
                }
                CardGrid { cards }
                PlayerClearanceSpacer()
            }
            .padding(.horizontal, Theme.Layout.contentInset)
            .padding(.top, Theme.Layout.contentInset)
        }
        .navigationTitle(page.title)
    }

    @ViewBuilder
    private var cards: some View {
        switch page {
        case .albums:
            ForEach(home?.albums ?? []) { album in
                NavigationLink(value: Destination.album(album.id)) {
                    CoverCardBody(coverURL: album.picUrl?.resizedImageURL(384), title: album.name, subtitle: album.artistName)
                }
                .buttonStyle(.cardPress)
            }
        case .artists:
            ForEach(home?.artists ?? []) { artist in
                NavigationLink(value: Destination.artist(artist.id)) { ProfileDetailArtistCardBody(artist: artist) }
                    .buttonStyle(.cardPress)
            }
        case .radars:
            ForEach(home?.radars ?? []) { radar in
                NavigationLink(value: Destination.radarPlaylist(radar.id)) {
                    CoverCardBody(coverURL: radar.coverURL?.resizedImageURL(384),
                                  title: radar.title, subtitle: radar.subtitle)
                }
                .buttonStyle(.cardPress)
            }
        case .discovery(_, let slot):
            ForEach(home?.playlists(in: slot) ?? []) { playlist in
                NavigationLink(value: Destination.playlist(playlist.id)) {
                    PlaylistCoverCard(playlist: playlist, subtitle: playlist.copywriter ?? playlist.creator?.nickname)
                }
                .buttonStyle(.cardPress)
            }
        case .daily, .recommendedSongs, .liked, .qishuiModes:
            EmptyView()
        }
    }
}

/// A recommended song list, laid out exactly like a playlist.
private struct AggregateSongsPage: View {
    let page: AggregatePage
    let home: AggregateProviderHome?
    let tracks: [Track]
    @State private var filter = ""
    @State private var sort: MusicLibrarySort = .original
    @State private var searchFocused = false
    private let player = PlayerService.shared

    init(page: AggregatePage, home: AggregateProviderHome?, tracks: [Track]) {
        self.page = page
        self.home = home
        self.tracks = tracks
    }

    private var isDaily: Bool { if case .daily = page { return true } else { return false } }

    private var isLoading: Bool {
        guard tracks.isEmpty, let home else { return false }
        switch page {
        case .daily: return home.isLoadingDaily
        case .recommendedSongs: return home.isLoadingRecommendedSongs
        case .liked: return home.suggestions.isLoading
        default: return home.discovery.isLoading
        }
    }

    private var error: String? {
        switch page {
        case .daily: return home?.dailyError
        case .recommendedSongs: return home?.recommendedSongsError
        case .liked: return home?.suggestions.likedError
        case .discovery(_, let slot):
            return home?.discovery.failedSlots.contains(slot) == true ? String(localized: "推荐加载失败，请重试") : nil
        case .radars, .qishuiModes, .albums, .artists: return nil
        }
    }

    var body: some View {
        let displayed = sort.tracks(tracks, matching: filter)
        SongCollectionSplitPage {
            if isLoading {
                MusicLibraryHeaderSkeleton(showsSaveButton: false)
            } else {
                header(displayed)
            }
        } content: {
            if isLoading {
                MusicLibraryLoadingView()
            } else if tracks.isEmpty, let error {
                ErrorStateView(message: error) {
                    Task {
                        if case .recommendedSongs = page {
                            await home?.loadRecommendedSongs(force: true)
                        } else {
                            await home?.load(force: true)
                        }
                    }
                }
                    .frame(minHeight: 300)
            } else if tracks.isEmpty {
                EmptyStateView(icon: "music.note.list", title: "暂无推荐歌曲").frame(minHeight: 300)
            } else if displayed.isEmpty {
                EmptyStateView(icon: "magnifyingglass", title: "没有匹配的歌曲",
                               subtitle: "试试其他歌名、歌手或专辑")
                    .frame(minHeight: 180)
            } else {
                MusicTrackPanel(
                    tracks: displayed,
                    showsLikeButton: true,
                    recommendationContext: isDaily && page.provider.supports(.recommendationFeedback) ? .daily : nil,
                    onRecommendationReduced: { home?.replaceDaily($0, with: $1) }
                )
            }
        }
        .loadingCrossfade(isLoading)
        .phoneCoverFlow(title: page.title, tracks: tracks, isLoading: isLoading && error == nil, cover: nil, source: .none, context: nil)
        .background {
            FlowingPalettePageBackground(
                palette: page.provider.palette,
                paletteKey: page.provider.flowingPaletteKey
            )
        }
        .musicLibraryNavigationTitle(page.title, enabled: true)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        #endif
    }

    private func header(_ displayed: [Track]) -> some View {
        PlaylistHeader(
            artworkURL: tracks.first?.album.picUrl,
            title: page.title,
            subtitle: page.provider.name,
            avatarURL: nil,
            metadataText: [String(localized: "\(tracks.count) 首歌曲"), isDaily ? page.provider.descriptor.dailySongsRefreshNote : nil]
                .compactMap { $0 }.joined(separator: " · "),
            filter: $filter, searchFocused: $searchFocused,
            searchPlaceholder: String(localized: "在推荐中搜索")
        ) {
            PlaylistPrimaryActions(
                isSaved: false, canSave: false, canPlay: !displayed.isEmpty, isSaving: false,
                onToggleSaved: {},
                onPlayAll: { player.play(tracks: displayed, source: .none) },
                showsSaveButton: false
            ) {
                Menu {
                    Menu {
                        Picker("排序方式", selection: $sort) {
                            ForEach(MusicLibrarySort.allCases, id: \.self) { order in
                                Text(LocalizedStringKey(order.rawValue)).tag(order)
                            }
                        }
                        .pickerStyle(.inline)
                        .labelsHidden()
                    } label: { Label("排序方式", systemImage: "arrow.up.arrow.down") }
                    DownloadCollectionButton(tracks: tracks, owner: "aggregate:\(page):\(SidebarResources.dailyPeriod())",
                                             name: page.title, enabled: !tracks.isEmpty, menuPresentation: true)
                } label: { PlaylistMoreLabel() }
                .accessibilityLabel("更多操作")
            }
        }
    }
}
