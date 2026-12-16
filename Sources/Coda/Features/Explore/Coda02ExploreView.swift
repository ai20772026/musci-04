// CUSTOM: coda02-port
import SwiftUI

struct Coda02ExploreView: View {
    private struct BrowseOption: Identifiable {
        let id: String
        let title: LocalizedStringKey
        let icon: String
        let destination: Destination
    }

    @ObservedObject private var aggregate = AggregateMode.shared
    private var phoneLayout = PhonePageLayout()

    var body: some View {
        let activeProviders = Set(aggregate.discoveryProviders)
        let platforms = AppPlatformRegistry.all().filter { platform in
            switch platform.source {
            case .music(let provider):
                return activeProviders.contains(provider)
            case .plugin: return true
            }
        }
        ScenePreservingScrollView {
            LazyVStack(alignment: .leading, spacing: HomeLayout.sectionSpacing) {
                AppTabRootTitleHeader(pageGapBelow: HomeLayout.sectionSpacing + 8)
                ForEach(platforms) { platform in
                    switch platform.source {
                    case .music(let provider):
                        providerSection(provider)
                    case .plugin(let kind, let pluginID):
                        #if os(iOS)
                        pluginSection(name: platform.name, kind: kind, pluginID: pluginID)
                        #else
                        EmptyView()
                        #endif
                    }
                }
                if platforms.isEmpty {
                    EmptyStateView(icon: "safari", title: "没有可探索的平台",
                                   subtitle: "启用平台后，这里会按平台展示推荐歌单和排行榜")
                        .frame(maxWidth: .infinity, minHeight: 280)
                }
                PlayerClearanceSpacer()
            }
            .padding(.horizontal, phoneLayout.contentInset)
            .pageHeaderTopPadding(phoneLayout.contentInset)
            .appTabRootTitleLift(pageTopPadding: phoneLayout.contentInset)
        }
        .appTabRootNavigationTitle("探索")
        // CUSTOM: coda02-port
        .coda02PageBackgroundStyle()
    }

    @ViewBuilder
    private func providerSection(_ provider: MusicProvider) -> some View {
        if provider.rawValue == "bilibili" {
            bilibiliSection(provider)
        } else if provider == .bodian {
            bodianSection(provider)
        } else {
            standardProviderSection(provider)
        }
    }

    private func bodianSection(_ provider: MusicProvider) -> some View {
        let treasureSlot = provider.homeDiscoverySlots.first {
            $0.rawValue == "treasurePlaylists" || provider.homeTitle(for: $0).contains("宝藏歌单库")
        }
        let treasureShelf = (provider.platform as? any PlatformExplore)?.exploreShelves.first {
            $0.title.contains("宝藏歌单库")
        }
        let treasureDestination: Destination
        if let treasureShelf {
            treasureDestination = .providerPlaylistCategory(provider, treasureShelf.title, treasureShelf.feed)
        } else if let treasureSlot {
            treasureDestination = .aggregate(.discovery(provider, treasureSlot))
        } else {
            treasureDestination = .providerPlaylistCategories(provider)
        }

        return VStack(alignment: .leading, spacing: Theme.Spacing.control) {
            HStack {
                Text(provider.name).font(Theme.Typography.sectionTitle).lineLimit(1)
                Spacer()
            }
            HStack(spacing: Theme.Spacing.control) {
                browseCard("宝藏歌单库", icon: "sparkles", destination: treasureDestination)
                browseCard("其他歌单", icon: "music.note.list",
                           destination: .providerPlaylistCategories(provider))
                browseCard("排行榜", icon: "chart.bar",
                           destination: .providerToplists(provider))
            }
        }
        .padding(Theme.Spacing.component)
        .foregroundStyle(.white)
        .background {
            GeometryReader { proxy in
                MusicAccountCardBackground(style: .flowing(provider), size: proxy.size)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous)
                .strokeBorder(.white.opacity(0.24), lineWidth: 0.5)
        }
        .accessibilityIdentifier("explore-provider-\(provider.rawValue)")
    }

    private func bilibiliSection(_ provider: MusicProvider) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.control) {
            HStack {
                Text(provider.name).font(Theme.Typography.sectionTitle).lineLimit(1)
                Spacer()
            }
            HStack(spacing: Theme.Spacing.control) {
                browseCard(
                    "推荐歌单", icon: "sparkles",
                    destination: bilibiliSearchDestination("推荐歌单", provider: provider)
                )
                browseCard("其他歌单", icon: "music.note.list",
                           destination: .providerPlaylistCategories(provider))
                browseCard(
                    "排行榜", icon: "chart.bar",
                    destination: bilibiliSearchDestination("音乐排行榜", provider: provider)
                )
            }
        }
        .padding(Theme.Spacing.component)
        .foregroundStyle(.white)
        .background {
            GeometryReader { proxy in
                MusicAccountCardBackground(style: .flowing(provider), size: proxy.size)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous)
                .strokeBorder(.white.opacity(0.24), lineWidth: 0.5)
        }
        .accessibilityIdentifier("explore-provider-\(provider.rawValue)")
    }

    private func bilibiliSearchDestination(_ query: String, provider: MusicProvider) -> Destination {
        .searchKind(SearchKindRoute(query: query, kind: .songs, source: .platform(provider)))
    }

    private func standardProviderSection(_ provider: MusicProvider) -> some View {
        let isSignedIn = aggregate.userID(of: provider) != nil
        let playlistSlots = provider.homeDiscoverySlots.filter {
            !provider.showsSongRows($0) && $0 != .radios
                && (isSignedIn || !provider.homeRequiresLogin($0))
        }
        let shelves = (provider.platform as? any PlatformExplore)?.exploreShelves ?? []
        let recommendation = recommendationOption(provider, playlistSlots: playlistSlots, shelves: shelves)
        let curatedShelf = shelves.first { $0.tier == .curated }
        let hasOtherPlaylists = playlistSlots.count > 1 || shelves.count > 1
            || shelves.contains { $0.tier != .recommended }
        var primaryOptions: [BrowseOption] = []
        if let recommendation { primaryOptions.append(recommendation) }
        if hasOtherPlaylists {
            primaryOptions.append(BrowseOption(
                id: "other-playlists", title: "其他歌单", icon: "music.note.list",
                destination: .providerPlaylistCategories(provider)))
        }
        if provider.supports(.toplists) {
            primaryOptions.append(BrowseOption(id: "toplists", title: "排行榜", icon: "chart.bar",
                                               destination: .providerToplists(provider)))
        } else if let curatedShelf {
            primaryOptions.append(BrowseOption(
                id: "curated:\(curatedShelf.feed.id)", title: LocalizedStringKey(curatedShelf.title),
                icon: "chart.bar",
                destination: .providerPlaylistCategory(provider, curatedShelf.title, curatedShelf.feed)))
        } else if provider.supports(.topArtists) {
            primaryOptions.append(BrowseOption(id: "top-artists", title: "推荐歌手", icon: "person.2",
                                               destination: .providerRecommendedArtists(provider)))
        }

        let includesRecommendedArtists = primaryOptions.contains { $0.id == "top-artists" }
        let extraOptions = supplementalOptions(
            provider, playlistSlots: playlistSlots,
            includesRecommendedArtists: includesRecommendedArtists
        )
        return Group {
            if !primaryOptions.isEmpty || !extraOptions.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Spacing.control) {
                    HStack {
                        Text(provider.name).font(Theme.Typography.sectionTitle).lineLimit(1)
                        Spacer()
                    }
                    if !primaryOptions.isEmpty {
                        HStack(spacing: Theme.Spacing.control) {
                            ForEach(primaryOptions) { option in
                                browseCard(option.title, icon: option.icon, destination: option.destination)
                            }
                        }
                    }
                    if !extraOptions.isEmpty {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3),
                                  spacing: Theme.Spacing.control) {
                            ForEach(extraOptions) { option in
                                browseCard(option.title, icon: option.icon, destination: option.destination)
                            }
                        }
                    }
                }
                .padding(Theme.Spacing.component)
                .foregroundStyle(.white)
                .background {
                    GeometryReader { proxy in
                        MusicAccountCardBackground(style: .flowing(provider), size: proxy.size)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Theme.Radius.large).strokeBorder(.white.opacity(0.24), lineWidth: 0.5))
                .accessibilityIdentifier("explore-provider-\(provider.rawValue)")
            }
        }
    }

    private func recommendationOption(_ provider: MusicProvider,
                                      playlistSlots: [HomeDiscoverySlot],
                                      shelves: [ExploreShelf]) -> BrowseOption? {
        if let slot = playlistSlots.first {
            return BrowseOption(id: "recommendation:\(slot.rawValue)",
                                title: LocalizedStringKey(provider.homeTitle(for: slot)),
                                icon: "sparkles",
                                destination: .aggregate(.discovery(provider, slot)))
        }
        if let shelf = shelves.first(where: { $0.tier == .recommended }) {
            return BrowseOption(id: "recommendation:\(shelf.feed.id)",
                                title: LocalizedStringKey(shelf.title), icon: "sparkles",
                                destination: .providerPlaylistCategory(provider, shelf.title, shelf.feed))
        }
        guard provider.supports(.recommendedPlaylists),
              provider.platform is any PlatformExplore else { return nil }
        return BrowseOption(id: "recommendation:default", title: "推荐歌单", icon: "sparkles",
                            destination: .providerPlaylistCategory(provider, "推荐歌单", .recommended))
    }

    private func supplementalOptions(_ provider: MusicProvider,
                                     playlistSlots: [HomeDiscoverySlot],
                                     includesRecommendedArtists: Bool) -> [BrowseOption] {
        var options = playlistSlots.dropFirst().map { slot in
            BrowseOption(id: "discovery:\(slot.rawValue)",
                         title: LocalizedStringKey(provider.homeTitle(for: slot)),
                         icon: "square.grid.2x2",
                         destination: .aggregate(.discovery(provider, slot)))
        }
        if provider.supports(.radarPlaylists), aggregate.userID(of: provider) != nil {
            options.append(BrowseOption(id: "radars", title: "雷达歌单",
                                        icon: "dot.radiowaves.left.and.right",
                                        destination: .aggregate(.radars(provider))))
        }
        if provider.supports(.topArtists), !includesRecommendedArtists {
            options.append(BrowseOption(id: "artists", title: "推荐歌手", icon: "person.2",
                                        destination: .providerRecommendedArtists(provider)))
        }
        return options
    }

    private func browseCard(_ title: LocalizedStringKey, icon: String, destination: Destination) -> some View {
        NavigationLink(value: destination) {
            VStack(alignment: .leading, spacing: Theme.Spacing.control) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                Text(title)
                    .font(Theme.Typography.secondary.weight(.medium))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 76, alignment: .leading)
            .padding(.horizontal, Theme.Spacing.component)
            .background(.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }

    // CUSTOM: coda02-port
    #if os(iOS)
    private func pluginSection(name: String, kind: ExternalPluginKind, pluginID: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.control) {
        HStack(spacing: Theme.Spacing.control) {
            Image(systemName: "puzzlepiece.extension")
                .font(.system(size: 24))
                .foregroundStyle(Theme.accent)
            Text(name).font(Theme.Typography.sectionTitle).lineLimit(1)
                Spacer()
            }
            NavigationLink(value: Destination.externalPluginBrowse(.init(
                pluginID: pluginID, pluginKind: kind, page: "__home__", title: name, payload: nil
            ))) {
                Label("打开插件主页", systemImage: "square.grid.2x2")
                    .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
                    .padding(.horizontal, Theme.Spacing.component)
                    .background(.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: Theme.Radius.large))
            }
            .buttonStyle(.plain)
        }
        .padding(Theme.Spacing.component)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous))
        .accessibilityIdentifier("explore-plugin-\(kind.rawValue)-\(pluginID)")
    }
    #endif
}
