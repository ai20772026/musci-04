// CUSTOM: coda02-port
import SwiftUI

struct ProviderPlaylistCategoriesView: View {
    let provider: MusicProvider

    @ObservedObject private var catalog = ExploreCatalog.shared
    @State private var recommendations: [PlaylistSummary] = []
    @State private var errorMessage: String?
    @State private var isLoading = false

    private var categories: [ExploreCategory] {
        ExploreCategory.all(of: [provider])
    }

    var body: some View {
        ScenePreservingScrollView {
            LazyVStack(alignment: .leading, spacing: Theme.Spacing.section) {
                if isLoading && recommendations.isEmpty {
                    ProgressView().frame(maxWidth: .infinity).padding(.vertical, Theme.Spacing.section)
                } else if let errorMessage, recommendations.isEmpty {
                    ErrorStateView(message: errorMessage) { Task { await load() } }
                } else if !recommendations.isEmpty {
                    SectionHeader(title: "推荐歌单")
                        .padding(.horizontal, Theme.Layout.contentInset)
                    CardGrid {
                        ForEach(recommendations) { playlist in
                            NavigationLink(value: Destination.playlist(playlist.id)) {
                                PlaylistCoverCard(playlist: playlist, badge: provider,
                                                  badgeLabel: String(localized: "\(playlist.trackCount) 首"))
                            }
                            .buttonStyle(.interactiveCard)
                        }
                    }
                    .padding(.horizontal, Theme.Layout.contentInset)
                }

                SectionHeader(title: "歌单分类")
                    .padding(.horizontal, Theme.Layout.contentInset)
                if categories.isEmpty {
                    EmptyStateView(icon: "music.note.list", title: "此平台暂未提供歌单分类")
                        .frame(maxWidth: .infinity, minHeight: 180)
                } else {
                    CardGrid(minWidth: 130) {
                        ForEach(categories) { category in
                            NavigationLink(value: Destination.exploreCategory(category.title)) {
                                Label(category.title, systemImage: "music.note.list")
                                    .frame(maxWidth: .infinity, minHeight: 64)
                            }
                            .buttonStyle(.interactiveCard)
                        }
                    }
                    .padding(.horizontal, Theme.Layout.contentInset)
                }
                PlayerClearanceSpacer()
            }
            .padding(.top, Theme.Spacing.component)
        }
        .navigationTitle(provider.name)
        .background {
            FlowingPalettePageBackground(
                palette: provider.palette,
                paletteKey: "provider-\(provider.rawValue)"
            )
        }
        .task { await load() }
    }

    @MainActor
    private func load() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            await catalog.load()
            recommendations = try await MusicProviderContext.scope(provider) {
                try await MusicLibrary.recommendResource()
            }
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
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
                        .onAppear { Task { await model.loadMore() } }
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
                paletteKey: "provider-\(provider.rawValue)"
            )
        }
        .task(id: ExploreCategoryModel.refreshKey(of: category)) { await model.refresh(category) }
    }
}
