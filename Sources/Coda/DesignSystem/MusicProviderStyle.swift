import SwiftUI

enum BilibiliPlatformStyle {
    static let brandColorHex = "FB7299"
    static let accentColor = Theme.color(fromHex: brandColorHex) ?? .pink
    static let paletteKey = "bilibili-\(brandColorHex)"
    static let palette: [Color] = [
        Color(hue: 0.953, saturation: 0.42, brightness: 1.0),
        Color(hue: 0.953, saturation: 0.55, brightness: 0.98),
        Color(hue: 0.953, saturation: 0.82, brightness: 0.72),
        Color(hue: 0.953, saturation: 0.25, brightness: 1.0),
    ]
}

extension MusicProvider {
    /// Four related tones from the platform's icon, for its generated mix covers.
    var palette: [Color] {
        if rawValue == "bilibili" { return BilibiliPlatformStyle.palette }
        return descriptor.palette.map { value in
            Color(red: Double(value >> 16 & 0xFF) / 255, green: Double(value >> 8 & 0xFF) / 255, blue: Double(value & 0xFF) / 255)
        }
    }

    var flowingPaletteKey: String {
        if rawValue == "bilibili" { return BilibiliPlatformStyle.paletteKey }
        return "provider-\(rawValue)-\(descriptor.palette.map { String($0, radix: 16) }.joined(separator: "-"))"
    }
}
