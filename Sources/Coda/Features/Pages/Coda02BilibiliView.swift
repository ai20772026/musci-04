// CUSTOM: coda02-port
import SwiftUI

enum Coda02BilibiliPlatformStyle {
    static let palette = [
        Color(red: 0.16, green: 0.59, blue: 0.88),
        Color(red: 0.20, green: 0.76, blue: 0.94),
        Color(red: 0.48, green: 0.31, blue: 0.82),
        Color(red: 0.08, green: 0.42, blue: 0.72),
    ]
}

struct Coda02BilibiliFlowingCardBackground: View {
    var body: some View {
        Coda02ProfileFluidBackground(palette: Coda02BilibiliPlatformStyle.palette)
            .overlay(Color.black.opacity(0.16))
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }
}

struct Coda02BilibiliExploreSearchView: View {
    let initialQuery: String?

    var body: some View {
        SearchView(
            query: initialQuery ?? "",
            scope: .platform(MusicProvider(rawValue: "bilibili") ?? .netease)
        )
        .navigationTitle(initialQuery ?? "其他探索")
        .navigationBarTitleDisplayMode(.inline)
        .background(Coda02BilibiliFlowingCardBackground())
    }
}

struct Coda02BilibiliExploreCategoriesView: View {
    private let categories = [
        "热门华语新歌", "2026 热歌榜", "抖音 BGM 合集", "全网高分单曲",
        "循环不腻，深夜治愈", "通勤单曲循环", "睡前轻音乐", "开车专用",
        "自习专注", "微醺氛围感", "独处慢歌", "华语流行",
        "R&B", "复古 disco", "citypop", "独立民谣", "日系 ACG",
        "韩流", "欧美摇滚", "lofi hiphop", "纯音乐 OST",
        "无损高音质", "现场 live 合集", "acoustic 不插电", "remix 混音",
        "纯伴奏", "老歌重制", "精选无损歌单", "高音质合集", "官方正版音源合集",
    ]

    var body: some View {
        ScenePreservingScrollView {
            LazyVStack(spacing: Theme.Spacing.small) {
                ForEach(categories, id: \.self) { category in
                    NavigationLink(value: Destination.bilibiliExploreSearch(category)) {
                        HStack {
                            Text(category).font(Theme.Typography.body).lineLimit(2)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(Theme.Typography.caption)
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.horizontal, Theme.Spacing.page)
                        .frame(minHeight: 56)
                        .background(.ultraThinMaterial,
                                    in: RoundedRectangle(cornerRadius: Theme.Radius.standard, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, Theme.Spacing.component)
                }
            }
            .padding(.top, Theme.Spacing.component)
            PlayerClearanceSpacer()
        }
        .navigationTitle("其他歌单")
        .navigationBarTitleDisplayMode(.inline)
        .background(Coda02BilibiliFlowingCardBackground())
    }
}

struct Coda02BilibiliView: View {
    var body: some View {
        Coda02BilibiliExploreSearchView(initialQuery: nil)
            .appTabRootNavigationTitle("比站")
    }
}
