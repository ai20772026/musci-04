// CUSTOM: coda02-port
import SwiftUI

struct Coda02PageBackgroundStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            // MainWindow supplies the solid fallback; page-level fills would
            // cover its flowing background and any custom animated page art.
            .background(Color.clear)
            #if os(iOS)
            .scrollContentBackground(.hidden)
            #elseif os(macOS)
            .scrollContentBackground(.hidden)
            #endif
    }
}

extension View {
    func coda02PageBackgroundStyle() -> some View {
        modifier(Coda02PageBackgroundStyle())
    }
}
