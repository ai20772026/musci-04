// CUSTOM: coda02-port
import SwiftUI

struct Coda02ExploreView: View {
    @ObservedObject private var aggregate = AggregateMode.shared
    // CUSTOM: coda02-port
    #if os(iOS)
    @ObservedObject private var musicFreePlugins = ExternalPluginRegistry.musicFree
    @ObservedObject private var myGoPlugins = ExternalPluginRegistry.myGo
    #endif
    private var phoneLayout = PhonePageLayout()

    var body: some View {
        ScenePreservingScrollView {
            LazyVStack(alignment: .leading, spacing: HomeLayout.sectionSpacing) {
                AppTabRootTitleHeader(pageGapBelow: HomeLayout.sectionSpacing + 8)
                if aggregate.browsingProviders.isEmpty {
                    EmptyStateView(icon: "safari", title: "没有可探索的平台",
                                   subtitle: "启用平台后，这里会按平台展示推荐歌单和排行榜")
                        .frame(minHeight: 280)
                } else {
                    ForEach(aggregate.browsingProviders) { provider in
                        providerSection(provider)
                    }
                }
                // CUSTOM: coda02-port
                #if os(iOS)
                ForEach(musicFreePlugins.plugins.filter(\.isEnabled)) { plugin in
                    pluginSection(name: plugin.name, kind: .musicFree, pluginID: plugin.id)
                }
                ForEach(myGoPlugins.plugins.filter(\.isEnabled)) { plugin in
                    pluginSection(name: plugin.name, kind: .myGo, pluginID: plugin.id)
                }
                #endif
                PlayerClearanceSpacer()
            }
            .padding(.horizontal, phoneLayout.contentInset)
            .appTabRootTitleLift()
        }
        .appTabRootNavigationTitle("探索")
    }

    private func providerSection(_ provider: MusicProvider) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.control) {
            Text(provider.name).font(Theme.Typography.sectionTitle)
            HStack(spacing: Theme.Spacing.control) {
                browseCard("推荐", icon: "sparkles",
                           destination: .providerPlaylistCategories(provider))
                browseCard("歌单分类", icon: "music.note.list",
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
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.large).strokeBorder(.white.opacity(0.24), lineWidth: 0.5))
    }

    private func browseCard(_ title: LocalizedStringKey, icon: String, destination: Destination) -> some View {
        NavigationLink(value: destination) {
            VStack(alignment: .leading, spacing: Theme.Spacing.control) {
                Image(systemName: icon).font(.system(size: 18, weight: .semibold))
                Text(title).font(Theme.Typography.secondary.weight(.medium)).lineLimit(1)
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
            HStack {
                Image(systemName: "puzzlepiece.extension").foregroundStyle(Theme.accent)
                Text(name).font(Theme.Typography.sectionTitle)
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
    }
    #endif
}
