import Foundation
import Testing
@testable import CodaCore

@Suite struct AggregateModeTests {
    private func context(_ provider: MusicProvider) -> MusicProviderContext {
        MusicProviderContext(provider: provider, defaults: UserDefaults(suiteName: "aggregate-\(UUID())")!)
    }

    @Test func scopesAreIndependentPerTask() async {
        let context = context(.netease)
        async let qq = MusicProviderContext.scope(.qq) { await Task.yield(); return context.current }
        async let kugou = MusicProviderContext.scope(.kugou) {
            async let child = context.current
            return await child
        }
        #expect(await qq == .qq)
        #expect(await kugou == .kugou)
        #expect(context.current == .netease)
    }

    @Test func baseIsTheFirstEnabledPlatformInOrder() {
        let order: [MusicProvider] = [.bodian, .qq, .netease, .qishui, .kugou]
        #expect(AggregateMode.base(order: order, candidates: [.netease, .qq]) == .qq)
        #expect(AggregateMode.base(order: order, candidates: [.kugou, .netease]) == .netease)
        #expect(AggregateMode.base(order: order, candidates: []) == nil)
    }

    @MainActor @Test func savedOrderKeepsEveryPlatformOnce() {
        TestPlatformRegistry.withDefaults {
            #expect(AggregateMode.normalized(["qq", "bodian", "qq", "unknown"])
                    == [.qq, .bodian, .netease, .kugou, .qishui])
            #expect(AggregateMode.normalized([]).map(\.rawValue)
                    == ["netease", "qq", "kugou", "qishui", "bodian"])
        }
    }

    @Test func defaultPlatformOrderUsesPreferredPlatformsThenOtherPlatforms() throws {
        let providers = try ["other", "bilibili", "migu", "kuwo", "bodian", "qishui", "kugou", "qq", "netease"]
            .map { try #require(MusicProvider(rawValue: $0)) }
        #expect(AggregateMode.defaultOrder(providers).map(\.rawValue)
                == ["netease", "qq", "kugou", "qishui", "bodian", "kuwo", "migu", "bilibili", "other"])
    }

    @Test func listeningModesAreKeptPerAccount() throws {
        let suite = "scene-cache-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let scenes = QishuiListeningScene.preferences + [.init(title: "深夜 EMO", mode: "scene_mode_emo", sceneID: 7)]
        QishuiSceneCache.save(scenes, userID: "a", defaults: defaults)
        #expect(QishuiSceneCache.load(userID: "a", defaults: defaults) == scenes)
        #expect(QishuiSceneCache.load(userID: "b", defaults: defaults).isEmpty)
    }

    @MainActor @Test func featuredCardsStillLoadingKeepTheirPlace() {
        TestPlatformRegistry.withDefaults {
            let home = AggregateProviderHome(provider: .netease, userID: "featured-slots")
            #expect(home.awaitsDaily)
            #expect(home.awaitsRadars)
            #expect(home.awaitsFeaturedPlaylists)
            let qishui = AggregateProviderHome(provider: .qishui, userID: "featured-slots")
            #expect(!qishui.awaitsRadars)
            #expect(!qishui.awaitsFeaturedPlaylists)
            #expect(qishui.isLoadingScenes)
        }
    }

    @Test func homeModulesCoverEachPlatformsSlots() {
        for provider in MusicProvider.allCases {
            let modules = provider.homeModules
            #expect(Set(modules).count == modules.count)
            let slots = modules.compactMap { module -> HomeDiscoverySlot? in
                if case .discovery(let slot) = module { return slot } else { return nil }
            }
            // QQ's trending repeats its 「猜你喜欢」 card.
            let expected = provider.homeDiscoverySlots.filter { !(provider == .qq && $0 == .trending) }
            #expect(Set(slots) == Set(expected))
        }
    }

    @MainActor @Test func recommendationCardsAreSelectedFromDeclaredNonPlaylistFeatures() throws {
        let playlistProvider = try #require(MusicProvider(rawValue: "test-playlist-only"))
        let songProvider = try #require(MusicProvider(rawValue: "test-recommended-songs"))
        let dailyProvider = try #require(MusicProvider(rawValue: "test-daily-songs"))
        PlatformRegistry.register(StubMusicPlatform(descriptor: PlatformDescriptor(
            provider: playlistProvider, name: "歌单平台", shortName: "歌单", palette: [0x111111],
            endpoints: [.recommendedPlaylists: .init("stub"), .toplists: .init("stub")]
        )))
        PlatformRegistry.register(StubMusicPlatform(descriptor: PlatformDescriptor(
            provider: songProvider, name: "歌曲平台", shortName: "歌曲", palette: [0x222222],
            endpoints: [.recommendedSongs: .init("stub")]
        )))
        PlatformRegistry.register(StubMusicPlatform(descriptor: PlatformDescriptor(
            provider: dailyProvider, name: "每日平台", shortName: "每日", palette: [0x333333],
            endpoints: [.dailySongs: .init("stub")]
        )))
        defer {
            PlatformRegistry.unregister(playlistProvider)
            PlatformRegistry.unregister(songProvider)
            PlatformRegistry.unregister(dailyProvider)
        }

        #expect(!AggregateMode.hasNonPlaylistRecommendations(playlistProvider, isSignedIn: true))
        #expect(AggregateMode.hasNonPlaylistRecommendations(songProvider, isSignedIn: false))
        #expect(AggregateMode.hasNonPlaylistRecommendations(dailyProvider, isSignedIn: true))
        #expect(!AggregateMode.hasNonPlaylistRecommendations(dailyProvider, isSignedIn: false))
    }

    @MainActor @Test func identifiersFindTheirPlatform() async throws {
        let api = PlatformCatalogStore.shared
        let song = ProviderSong(id: 1, name: "a", artists: "b", album: "c", coverURL: nil, duration: 1,
                                source: .qq, qqMid: "aggregate-test")
        let track = try api.register(song)
        #expect(api.provider(ofID: track.id) == .qq)
        #expect(track.provider == .qq)
        #expect(api.provider(ofID: 42) == .netease)
        #expect(api.provider(ofID: 0) == nil)
        let context = context(.netease)
        #expect(await context.route(for: track.id) == .qq)
        #expect(await context.route(for: 42) == nil)
    }

    @MainActor @Test func mixDetailListsEachArtistOnce() throws {
        let tracks = try ["甲 / 乙", "乙", "丙"].enumerated().map { index, artists in
            try PlatformCatalogStore.shared.register(ProviderSong(id: index, name: "n", artists: artists, album: "", coverURL: nil,
                                                              duration: 1, source: .qq, qqMid: "aggregate-artists-\(index)"))
        }
        #expect(AggregateHomeModel.artists(in: tracks) == "甲、乙、丙")
        #expect(AggregateHomeModel.artists(in: tracks, limit: 2).hasPrefix("甲、乙"))
    }

    @Test func modulesMostlyCoveredByAnEarlierOneAreRepeats() {
        #expect(AggregateProviderHome.repeats([1, 2, 3, 4], of: [[1, 2, 9]]))
        #expect(!AggregateProviderHome.repeats([1, 2, 3, 4], of: [[1, 8, 9]]))
        #expect(!AggregateProviderHome.repeats([], of: [[1]]))
    }

    @MainActor @Test func chartsOfEveryPlatformTakeTurnsAndSurviveAFailure() async throws {
        try await TestPlatformRegistry.withDefaults {
            func chart(_ id: Int) throws -> ToplistItem {
                try JSONDecoder().decode(ToplistItem.self, from: Data(#"{"id":\#(id),"name":"榜"}"#.utf8))
            }
            let model = HomeViewModel()
            let lists: [MusicProvider: [ToplistItem]] = [
                .netease: [try chart(1), try chart(3_778_678), try chart(2)],
                .qq: [try chart(-1), try chart(-2)],
            ]
            struct Offline: Error {}
            await model.loadToplists(of: [.netease, .qq, .kugou]) {
                guard let charts = lists[MusicProviderContext.shared.current] else { throw Offline() }
                return charts
            }
            #expect(model.toplists.map(\.id) == [3_778_678, -1, 1, -2, 2])
            #expect(model.toplistProviders[-2] == .qq)
            #expect(model.toplistProviders[2] == .netease)
            #expect(model.failedToplistProviders == [.kugou])
            #expect(!model.loadingModules.contains(.toplists))
            // Leaving a platform removes its charts; a failed refresh keeps the others.
            await model.loadToplists(of: [.qq]) { throw Offline() }
            #expect(model.toplists.map(\.id) == [-1, -2])
        }
    }
}
