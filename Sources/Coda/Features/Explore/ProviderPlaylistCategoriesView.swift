// CUSTOM: coda02-port
import SwiftUI

struct ProviderPlaylistCategoriesView: View {
    let provider: MusicProvider

    @ObservedObject private var aggregate = AggregateMode.shared
    @ObservedObject private var catalog = ExploreCatalog.shared

    private var categories: [ExploreCategory] {
        ExploreCategory.all(of: [provider])
    }

    private var homePlaylistSlots: [HomeDiscoverySlot] {
        let slots = provider.homeDiscoverySlots.filter {
            !provider.showsSongRows($0) && $0 != .radios
                && (aggregate.userID(of: provider) != nil || !provider.homeRequiresLogin($0))
        }
        if provider == .bodian {
            return slots.filter { !["personalPlaylists", "treasurePlaylists"].contains($0.rawValue) }
        }
        return Array(slots.dropFirst())
    }

    var body: some View {
        ScenePreservingScrollView {
            LazyVStack(alignment: .leading, spacing: Theme.Spacing.small) {
                ForEach(categories) { category in
                    if let feed = category.sources.first(where: { $0.provider == provider })?.feed {
                        NavigationLink(value: Destination.providerPlaylistCategory(
                            provider, category.title, feed
                        )) {
                            HStack {
                                Text(category.title)
                                    .font(Theme.Typography.body)
                                    .foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(Theme.Typography.caption)
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(.horizontal, Theme.Spacing.page)
                            .frame(minHeight: 56)
                            .contentShape(Rectangle())
                            .background(.ultraThinMaterial,
                                        in: RoundedRectangle(cornerRadius: Theme.Radius.standard,
                                                             style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, Theme.Spacing.component)
                    }
                }
                ForEach(homePlaylistSlots, id: \.rawValue) { slot in
                    NavigationLink(value: Destination.aggregate(.discovery(provider, slot))) {
                        HStack {
                            Text(LocalizedStringKey(provider.homeTitle(for: slot)))
                                .font(Theme.Typography.body)
                                .foregroundStyle(.primary)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(Theme.Typography.caption)
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.horizontal, Theme.Spacing.page)
                        .frame(minHeight: 56)
                        .contentShape(Rectangle())
                        .background(.ultraThinMaterial,
                                    in: RoundedRectangle(cornerRadius: Theme.Radius.standard,
                                                         style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, Theme.Spacing.component)
                }

                if categories.isEmpty && homePlaylistSlots.isEmpty {
                    EmptyStateView(icon: "music.note.list", title: "暂无其他公开歌单分类")
                        .padding(.vertical, Theme.Spacing.section)
                }

                PlayerClearanceSpacer()
            }
        }
        .navigationTitle("其他歌单")
        .background {
            FlowingPalettePageBackground(
                palette: provider.palette,
                paletteKey: provider.flowingPaletteKey
            )
        }
        .accessibilityIdentifier("provider-playlist-category-picker-\(provider.rawValue)")
        .task { await catalog.load() }
    }
}

struct ProviderPlaylistCategoryView: View {
    let provider: MusicProvider
    let title: String
    private let category: ExploreCategory
    private var phoneLayout = PhonePageLayout()
    @StateObject private var model: ExploreCategoryModel

    init(provider: MusicProvider, title: String, feed: ExploreFeed) {
        self.provider = provider
        self.title = title
        category = ExploreCategory(title: title, sources: [.init(provider: provider, feed: feed)])
        _model = StateObject(wrappedValue: ExploreCategoryModel())
    }

    var body: some View {
        ScenePreservingScrollView {
            LazyVStack(alignment: .leading, spacing: Theme.Spacing.section) {
                CardGrid {
                    ForEach(Array(model.items.enumerated()), id: \.element.id) { index, item in
                        NavigationLink(value: Destination.playlist(item.playlist.id)) {
                            PlaylistCoverCard(playlist: item.playlist, badge: item.provider) {
                                Task { await ExplorePlayback.play(item.playlist, provider: item.provider) }
                            }
                        }
                        .buttonStyle(.cardPress)
                        .staggeredAppearance(index: index % 10, id: "provider-playlists-\(item.id)")
                    }
                }
                .padding(.horizontal, phoneLayout.contentInset)
                .pageHeaderTopPadding(8)

                if model.isLoading {
                    ProgressView().controlSize(.small)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Theme.Spacing.phonePage)
                } else if let error = model.errorMessage {
                    ErrorStateView(message: error) { Task { await model.loadMore() } }
                } else if model.hasMore {
                    Color.clear.frame(height: 1)
                        .id(model.revision)
                        .onAppear { Task { await model.loadMore() } }
                    Button("加载更多") { Task { await model.loadMore() } }
                        .frame(maxWidth: .infinity, minHeight: 44)
                } else if model.items.isEmpty, model.isSettled {
                    EmptyStateView(icon: "music.note.list", title: "暂无歌单")
                        .padding(.vertical, Theme.Spacing.section)
                }

                PlayerClearanceSpacer()
            }
        }
        .navigationTitle(LocalizedStringKey(title))
        .background {
            FlowingPalettePageBackground(
                palette: provider.palette,
                paletteKey: provider.flowingPaletteKey
            )
        }
        .task(id: ExploreCategoryModel.refreshKey(of: category)) { await model.refresh(category) }
    }
}
