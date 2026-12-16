// CUSTOM: coda02-port
import SwiftUI

struct Coda02BilibiliView: View {
    private var provider: MusicProvider? {
        AppPlatformRegistry.all().compactMap(\.provider).first { $0.rawValue == "bilibili" }
    }

    var body: some View {
        Group {
            if let provider {
                ProviderPlaylistCategoriesView(provider: provider)
            } else {
                EmptyStateView(
                    icon: "puzzlepiece.extension",
                    title: "哔哩哔哩插件未启用",
                    subtitle: "安装并启用哔哩哔哩插件后，可浏览推荐视频与分类"
                )
                .frame(maxWidth: .infinity, minHeight: 300)
            }
        }
        .appTabRootNavigationTitle("哔哩哔哩")
    }
}
