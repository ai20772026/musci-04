// CUSTOM: coda02-port
import SwiftUI

struct Coda02PageBackgroundStyle: ViewModifier {
    @AppStorage(Theme.pageBackgroundEnabledKey) private var pageBackgroundEnabled = false
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .background(pageBackgroundEnabled ? Color.clear : Theme.LikedMusic.background(colorScheme))
            #if os(iOS)
            .scrollContentBackground(pageBackgroundEnabled ? .hidden : .automatic)
            #elseif os(macOS)
            .scrollContentBackground(pageBackgroundEnabled ? .hidden : .automatic)
            #endif
    }
}

extension View {
    func coda02PageBackgroundStyle() -> some View {
        modifier(Coda02PageBackgroundStyle())
    }
}
