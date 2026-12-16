// CUSTOM: coda02-port
import SwiftUI

struct Coda02ExploreView: View {
    @ObservedObject private var aggregate = AggregateMode.shared
    private var phoneLayout = PhonePageLayout()

    var body: some View {
        let activeProviders = Set(aggregate.browsingProviders)
        let platforms = AppPlatformRegistry.all().filter { platform in
            switch platform.source {
            case .music(let provider):
                return provider.rawValue == "bilibili" || activeProviders.contains(provider)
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

    private func providerSection(_ provider: MusicProvider) -> some View {
        let playlistSlots = provider.homeDiscoverySlots.filter {
            !provider.showsSongRows($0)
        }
        let recommendationTitle: LocalizedStringKey
        let recommendationDestination: Destination
        if let first = playlistSlots.first {
            recommendationTitle = provider == .kugou && first == .playlists
                ? "推荐" : LocalizedStringKey(provider.homeTitle(for: first))
            recommendationDestination = .aggregate(.discovery(provider, first))
        } else {
            recommendationTitle = "推荐歌单"
            recommendationDestination = .providerPlaylistCategory(provider, "推荐歌单", .recommended)
        }
        return VStack(alignment: .leading, spacing: Theme.Spacing.control) {
            HStack {
                Text(provider.name).font(Theme.Typography.sectionTitle).lineLimit(1)
                Spacer()
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())],
                      spacing: Theme.Spacing.control) {
                if !playlistSlots.isEmpty {
                    browseCard(recommendationTitle, icon: "sparkles",
                               destination: recommendationDestination)
                    ForEach(Array(playlistSlots.dropFirst()), id: \.rawValue) { slot in
                        browseCard(LocalizedStringKey(provider.homeTitle(for: slot)),
                                   icon: "square.grid.2x2",
                                   destination: .aggregate(.discovery(provider, slot)))
                    }
                } else if provider.supports(.recommendedPlaylists) {
                    browseCard("推荐歌单", icon: "sparkles",
                               destination: .providerPlaylistCategory(provider, "推荐歌单", .recommended))
                }
                if provider.rawValue == "bilibili" {
                    if let platform = provider.platform as? any PlatformExplore {
                        ForEach(platform.exploreShelves.filter { $0.tier != .recommended },
                                id: \.feed.id) { shelf in
                            let icon = shelf.tier == .popular ? "flame.fill"
                                : shelf.tier == .curated ? "chart.bar.fill" : "square.grid.2x2"
                            browseCard(LocalizedStringKey(shelf.title), icon: icon,
                                       destination: .providerPlaylistCategory(provider, shelf.title, shelf.feed))
                        }
                    }
                    browseCard("其他歌单", icon: "music.note.list", destination: .bilibili)
                } else {
                    browseCard("其他歌单", icon: "music.note.list",
                               destination: .providerPlaylistCategories(provider))
                }
                if provider.supports(.toplists) {
                    browseCard("排行榜", icon: "chart.bar",
                               destination: .providerToplists(provider))
                }
                if provider.supports(.radarPlaylists), aggregate.userID(of: provider) != nil {
                    browseCard("雷达歌单", icon: "dot.radiowaves.left.and.right",
                               destination: .aggregate(.radars(provider)))
                }
                if provider == .kugou {
                    browseCard("热藏", icon: "flame",
                               destination: .exploreCategory("热藏"))
                }
                if provider.supports(.topArtists) {
                    browseCard("推荐歌手", icon: "person.2",
                               destination: .providerRecommendedArtists(provider))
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
