// CUSTOM: coda02-port
import SwiftUI

struct Coda02ProfileFluidBackground: View {
    let palette: [Color]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(hex: String) {
        palette = ArtworkPalette.flowingColors(fromHex: hex)
    }

    init(palette: [Color]) {
        self.palette = palette
    }

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            ZStack {
                LinearGradient(colors: [palette[0], palette[1], palette[3], palette[2]],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                cloud(index: 0, time: time, center: CGPoint(x: 0.22, y: 0.18), size: 0.78)
                cloud(index: 1, time: time, center: CGPoint(x: 0.76, y: 0.32), size: 0.66)
                cloud(index: 2, time: time, center: CGPoint(x: 0.42, y: 0.72), size: 0.82)
                cloud(index: 3, time: time, center: CGPoint(x: 0.82, y: 0.82), size: 0.58)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func cloud(index: Int, time: TimeInterval, center: CGPoint, size: CGFloat) -> some View {
        let phase = time * (0.16 + Double(index) * 0.025)
        let x = center.x + sin(phase + Double(index)) * 0.08
        let y = center.y + cos(phase * 0.82 + Double(index)) * 0.07
        return GeometryReader { proxy in
            Circle()
                .fill(palette[index % palette.count].opacity(0.72))
                .frame(width: proxy.size.width * size, height: proxy.size.width * size)
                .blur(radius: proxy.size.width * 0.09)
                .position(x: proxy.size.width * x, y: proxy.size.height * y)
        }
    }
}
