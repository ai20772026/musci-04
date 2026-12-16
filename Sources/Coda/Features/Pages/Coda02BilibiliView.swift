// CUSTOM: coda02-port
import SwiftUI

struct Coda02BilibiliView: View {
    private var phoneLayout = PhonePageLayout()

    private var provider: MusicProvider? {
        AppPlatformRegistry.all().compactMap(\.provider).first { $0.rawValue == "bilibili" }
    }

    var body: some View {
        Group {
            if let provider {
                browsePage(provider)
            } else {
                EmptyStateView(
                    icon: "puzzlepiece.extension",
                    title: "哔哩哔哩插件未启用",
                    subtitle: "安装并启用哔哩哔哩插件后，可浏览推荐、热门视频和音乐排行榜"
                )
                .frame(maxWidth: .infinity, minHeight: 300)
            }
        }
        .appTabRootNavigationTitle("哔哩哔哩")
    }

    private func browsePage(_ provider: MusicProvider) -> some View {
        let shelves = (provider.platform as? any PlatformExplore)?.exploreShelves ?? []
        return ScenePreservingScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.section) {
                VStack(alignment: .leading, spacing: Theme.Spacing.control) {
                    Text(provider.name)
                        .font(Theme.Typography.cardTitle)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())],
                              spacing: Theme.Spacing.control) {
                        ForEach(shelves, id: \.feed.id) { shelf in
                            NavigationLink(value: Destination.providerPlaylistCategory(
                                provider, shelf.title, shelf.feed
                            )) {
                                VStack(alignment: .leading, spacing: Theme.Spacing.control) {
                                    Image(systemName: exploreIcon(for: shelf.tier))
                                        .font(.system(size: 18, weight: .semibold))
                                    Text(shelf.title)
                                        .font(Theme.Typography.secondary.weight(.medium))
                                        .lineLimit(1)
                                }
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity, minHeight: 76, alignment: .leading)
                                .padding(.horizontal, Theme.Spacing.component)
                                .background(.white.opacity(0.16),
                                            in: RoundedRectangle(cornerRadius: 12))
                            }
                            .buttonStyle(.plain)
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
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous)
                        .strokeBorder(.white.opacity(0.24), lineWidth: 0.5)
                }
                .padding(.horizontal, phoneLayout.contentInset)
                .padding(.top, Theme.Spacing.component)
                PlayerClearanceSpacer()
            }
        }
        .background {
            FlowingPalettePageBackground(
                palette: provider.palette,
                paletteKey: provider.flowingPaletteKey
            )
        }
    }

    private func exploreIcon(for tier: ExploreTier) -> String {
        switch tier {
        case .recommended: "sparkles"
        case .popular: "flame.fill"
        case .curated: "chart.bar.fill"
        case .styles: "square.grid.2x2"
        }
    }
}
