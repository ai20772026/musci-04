import Combine
import Foundation

/// Shared home-feed resources for one platform.
@MainActor
final class AggregateProviderHome: ObservableObject, Identifiable {
    /// The user ID of a platform browsed without an account.
    nonisolated static let guestID = "guest"
    let provider: MusicProvider
    let userID: String
    /// Personal modules (daily songs, radars) need an account.
    var isSignedIn: Bool { userID != Self.guestID }
    nonisolated let id: String
    let discovery = HomeDiscoveryModel()
    let suggestions = HomeSongSuggestionsModel()
    @Published private(set) var daily: [Track] = []
    @Published private(set) var recommendedSongs: [Track] = []
    @Published private(set) var radars: [RadarPlaylist] = []
    @Published private(set) var isLoadingDaily = false
    @Published private(set) var isLoadingRecommendedSongs = false
    @Published private(set) var dailyError: String?
    @Published private(set) var recommendedSongsError: String?
    private let dailyGate = PanelRefreshGate()
    private let recommendedSongsGate = PanelRefreshGate()
    private let radarGate = PanelRefreshGate()
    @Published private(set) var albums: [AlbumSummary] = []
    @Published private(set) var artists: [ArtistSummary] = []
    private let catalogGate = PanelRefreshGate()
    @Published private(set) var scenes: [QishuiListeningScene] = []
    /// Until the first answer, successful or not. The last known modes show meanwhile.
    @Published private(set) var isLoadingScenes: Bool
    @Published private(set) var scenesError: String?
    private let scenesGate = PanelRefreshGate()

    init(provider: MusicProvider, userID: String) {
        self.provider = provider
        self.userID = userID
        id = "\(provider.rawValue):\(userID)"
        let saved = provider.homeModules.contains(.scenes) ? QishuiSceneCache.load(userID: userID) : []
        scenes = saved
        isLoadingScenes = saved.isEmpty
    }

    var dailyTitle: String { Self.dailyTitle(of: provider) }

    /// Reads the platform-provided title for its daily songs.
    nonisolated static func dailyTitle(of provider: MusicProvider) -> String {
        provider.homeDailyTitle
    }

    /// A module's playlists, without the one the daily card already plays.
    func playlists(in slot: HomeDiscoverySlot) -> [PlaylistSummary] {
        guard case .playlists(let items) = discovery.contents[slot] else { return [] }
        let feed = provider.platform as? any PlatformHomeFeed
        return items.filter { feed?.isDailyPlaylist($0.id) != true }
    }

    /// Not cancelled by the page that asked for it: a page that restarts its load
    /// while the accounts settle would otherwise drop requests already under way,
    /// and the gates would turn the second attempt away.
    func load(force: Bool) async {
        // Every request below reads this platform as the current one.
        await MusicProviderContext.scope(provider) {
            await Task {
                async let songs: Void = loadDaily(force: force)
                async let shelves: Void = discovery.load(loggedIn: isSignedIn, force: force)
                async let similar: Void = loadSuggestions(force: force)
                async let radar: Void = loadRadars(force: force)
                async let catalog: Void = loadCatalog(force: force)
                async let modes: Void = loadScenes(force: force)
                _ = await (songs, shelves, similar, radar, catalog, modes)
            }.value
        }
    }

    private func loadDaily(force: Bool) async {
        guard isSignedIn, provider.supports(.dailySongs) else { return }
        let key = "\(MusicProviderContext.shared.authenticationKey ?? ""):\(SidebarResources.dailyPeriod())"
        guard let ticket = dailyGate.begin(key: key, lifetime: 1800, force: force) else { return }
        isLoadingDaily = true
        var success = false
        defer {
            if dailyGate.isCurrent(ticket) { isLoadingDaily = false }
            dailyGate.finish(ticket, success: success)
        }
        do {
            let tracks = try await MusicLibrary.dailyRecommendSongs()
            guard dailyGate.accepts(ticket) else { return }
            daily = tracks
            dailyError = nil
            success = true
        } catch {
            guard dailyGate.accepts(ticket) else { return }
            dailyError = error.localizedDescription
        }
    }

    func loadRecommendedSongs(force: Bool) async {
        await MusicProviderContext.scope(provider) {
            guard provider.supports(.recommendedSongs) else { return }
            let key = MusicProviderContext.shared.authenticationKey ?? ""
            guard let ticket = recommendedSongsGate.begin(key: key, lifetime: 900, force: force) else { return }
            isLoadingRecommendedSongs = true
            var success = false
            defer {
                if recommendedSongsGate.isCurrent(ticket) { isLoadingRecommendedSongs = false }
                recommendedSongsGate.finish(ticket, success: success)
            }
            do {
                let tracks = try await MusicLibrary.recommendedSongs()
                guard recommendedSongsGate.accepts(ticket) else { return }
                recommendedSongs = tracks
                recommendedSongsError = nil
                success = true
            } catch {
                guard recommendedSongsGate.accepts(ticket) else { return }
                recommendedSongsError = error.localizedDescription
            }
        }
    }

    private func loadCatalog(force: Bool) async {
        guard provider.supports(.newAlbums) || provider.supports(.topArtists),
              let ticket = catalogGate.begin(key: MusicProviderContext.shared.authenticationKey ?? "", lifetime: 1800, force: force) else { return }
        var success = false
        defer { catalogGate.finish(ticket, success: success) }
        let provider = provider
        async let newAlbums = provider.supports(.newAlbums) ? try? await MusicLibrary.newAlbums(limit: 30) : []
        async let topArtists = provider.supports(.topArtists) ? try? await MusicLibrary.topArtists(limit: 60) : []
        let (freshAlbums, freshArtists) = await (newAlbums, topArtists)
        guard catalogGate.accepts(ticket) else { return }
        // A failed half keeps its previous content and is asked again next time.
        if let freshAlbums { albums = freshAlbums }
        if let freshArtists { artists = freshArtists }
        success = freshAlbums != nil && freshArtists != nil
    }

    private func loadScenes(force: Bool) async {
        guard provider.homeModules.contains(.scenes),
              let feed = provider.platform as? any PlatformQishuiFeed,
              let ticket = scenesGate.begin(key: MusicProviderContext.shared.authenticationKey ?? "", lifetime: 900, force: force) else {
            if provider.homeModules.contains(.scenes) { isLoadingScenes = false }
            return
        }
        isLoadingScenes = scenes.isEmpty
        scenesError = nil
        var success = false
        defer {
            if scenesGate.isCurrent(ticket) { isLoadingScenes = false }
            scenesGate.finish(ticket, success: success)
        }
        do {
            let fresh = try await feed.listeningScenes()
            guard scenesGate.accepts(ticket) else { return }
            if !fresh.isEmpty, fresh != scenes {
                scenes = fresh
                QishuiSceneCache.save(fresh, userID: userID)
            }
            success = true
        } catch {
            guard scenesGate.accepts(ticket) else { return }
            scenesError = error.localizedDescription
        }
    }

    func replaceDaily(_ rejected: Track, with replacement: Track) {
        daily.replaceRecommendation(rejected, with: replacement)
    }

    private func loadRadars(force: Bool) async {
        guard isSignedIn, provider.supports(.radarPlaylists),
              let ticket = radarGate.begin(key: MusicProviderContext.shared.authenticationKey ?? "", lifetime: 900, force: force) else { return }
        var success = false
        defer {
            radarGate.finish(ticket, success: success)
        }
        guard let fresh = try? await MusicLibrary.radarPlaylists(), radarGate.accepts(ticket) else { return }
        radars = fresh
        success = true
    }

    func loadSuggestions(force: Bool) async {
        guard isSignedIn, provider.supports(.personalizedSuggestions) else { return }
        let liked = AggregateMode.shared.likedIDs(of: provider)
        guard !liked.isEmpty else { return }
        let context = HomeSongSuggestionsModel.Context(accountKey: id, uid: Int(userID), likedIDs: liked.sorted())
        let current = PlayerService.shared.currentTrack.flatMap { $0.provider == provider ? $0 : nil }
        await MusicProviderContext.scope(provider) {
            if force { await suggestions.load(context: context, currentTrack: current) }
            else { await suggestions.loadIfNeeded(context: context, currentTrack: current) }
        }
    }
}

/// What a featured card opens.
enum AggregateFeatureAction: Hashable {
    case open(Destination)
    case fm(MusicProvider)
    case qqScene
    case qishuiScene(QishuiListeningScene)
    case heartbeat
    case similarArtists
}

struct AggregateFeature: Identifiable, Equatable {
    let id: String
    let provider: MusicProvider
    let headline: String
    let caption: String
    let detail: String
    let action: AggregateFeatureAction
    /// Songs behind the card, when they are already loaded.
    var tracks: [Track] = []

    var playlistID: Int? {
        switch action {
        case .open(.playlist(let id)), .open(.radarPlaylist(let id)): return id
        default: return nil
        }
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id && lhs.provider == rhs.provider && lhs.headline == rhs.headline
            && lhs.caption == rhs.caption && lhs.detail == rhs.detail
            && lhs.action == rhs.action && lhs.tracks.map(\.id) == rhs.tracks.map(\.id)
    }
}

@MainActor
final class AggregateHomeModel: ObservableObject {
    static let shared = AggregateHomeModel()
    @Published private(set) var homes: [AggregateProviderHome] = []
    private var observations: [String: AnyCancellable] = [:]
    private var cachedFeatureCards: [AggregateFeature]?

    private init() {}

    /// Keeps each platform's loaded page; a changed account starts over.
    func sync() {
        let mode = AggregateMode.shared
        let providers = AppPlatformRegistry.musicProviders(intersecting: mode.discoveryProviders)
        let next = providers.map { provider -> AggregateProviderHome in
            let userID = mode.isEnabled(provider)
                ? mode.userID(of: provider) ?? AggregateProviderHome.guestID
                : AggregateProviderHome.guestID
            return homes.first { $0.provider == provider && $0.userID == userID }
                ?? AggregateProviderHome(provider: provider, userID: userID)
        }
        guard next.map(\.id) != homes.map(\.id) else { return }
        cachedFeatureCards = nil
        homes = next
        let ids = Set(next.map(\.id))
        observations = observations.filter { ids.contains($0.key) }
        for home in next where observations[home.id] == nil {
            // Several slots finish together; redraw the page once for each burst.
            observations[home.id] = Publishers.Merge3(home.objectWillChange, home.discovery.objectWillChange,
                                                      home.suggestions.objectWillChange)
                .throttle(for: .milliseconds(120), scheduler: DispatchQueue.main, latest: true)
                .sink { [weak self] _ in
                    self?.cachedFeatureCards = nil
                    self?.objectWillChange.send()
                }
        }
    }

    func home(of provider: MusicProvider) -> AggregateProviderHome? { homes.first { $0.provider == provider } }

    func load(force: Bool) async {
        sync()
        let providers = Set(AggregateMode.shared.recommendationProviders)
        await withTaskGroup(of: Void.self) { group in
            for home in homes where providers.contains(home.provider) {
                group.addTask { await home.load(force: force) }
            }
        }
    }

    /// Interleave each platform's cards so every platform appears near the start of the row.
    var featureCards: [AggregateFeature] {
        if let cachedFeatureCards { return cachedFeatureCards }
        let groups = homes.map(features)
        let cards = (0..<(groups.map(\.count).max() ?? 0)).flatMap { index in
            groups.compactMap { $0.indices.contains(index) ? $0[index] : nil }
        }
        cachedFeatureCards = cards
        return cards
    }

    private func features(of home: AggregateProviderHome) -> [AggregateFeature] {
        let provider = home.provider
        var mixes: [AggregateFeature] = []
        if !home.daily.isEmpty {
            mixes.append(.init(id: "daily:\(home.id)", provider: provider,
                               headline: home.dailyTitle, caption: String(localized: "专属推荐"),
                               detail: Self.artists(in: home.daily),
                               action: .open(.aggregate(.daily(provider))), tracks: home.daily))
        }
        // Continuous recommendations follow the account's taste.
        switch home.isSignedIn ? provider.homeContinuousMix : nil {
        case .scenes:
            guard provider.homeModules.contains(.scenes),
                  provider.platform is any PlatformQishuiFeed else { break }
            mixes.append(.init(id: "scene:\(home.id)", provider: provider,
                               headline: provider.homeContinuousMixTitle, caption: String(localized: "连续推荐"),
                               detail: String(localized: "根据你的口味，一首接一首"),
                               action: .qishuiScene(.defaultRecommendation)))
        case .guessYouLike:
            mixes.append(.init(id: "fm:\(home.id)", provider: provider,
                               headline: provider.homeContinuousMixTitle, caption: String(localized: "连续推荐"),
                               detail: String(localized: "根据你的口味，一首接一首"), action: .qqScene))
        case .personalFM:
            mixes.append(.init(id: "fm:\(home.id)", provider: provider,
                               headline: provider.homeContinuousMixTitle, caption: String(localized: "连续推荐"),
                               detail: String(localized: "根据你的口味，一首接一首"), action: .fm(provider)))
        case nil: break
        }
        return mixes
    }

    static func artists(in tracks: [Track], limit: Int = 6) -> String {
        var seen = Set<String>()
        let names = tracks.flatMap { $0.artists.map(\.name) }
            .flatMap { $0.components(separatedBy: " / ") }
            .filter { !$0.isEmpty && seen.insert($0).inserted }
        guard names.count > limit else { return names.joined(separator: "、") }
        return String(localized: "\(names.prefix(limit).joined(separator: "、"))以及其他")
    }
}
