import CoreGraphics
import SwiftUI

/// Dominant-color extraction for artwork-driven backgrounds
/// (kaset's ColorExtractor approach: tiny bitmap, saturation-weighted averages).
struct ArtworkColors: Equatable {
    var primary: Color
    var secondary: Color
    // CUSTOM: coda02-port
    var accentHex: String

    static let fallback = ArtworkColors(
        primary: Color(red: 0.16, green: 0.16, blue: 0.20),
        secondary: Color(red: 0.09, green: 0.09, blue: 0.12),
        accentHex: "EC4949"
    )
}

enum ArtworkPalette {
    private final class Box: NSObject {
        let colors: ArtworkColors
        init(_ colors: ArtworkColors) { self.colors = colors }
    }

    private nonisolated(unsafe) static let cache: NSCache<NSString, Box> = {
        let cache = NSCache<NSString, Box>()
        cache.countLimit = 256
        return cache
    }()

    @MainActor
    static func extract(from image: PlatformImage, cacheKey: String) -> ArtworkColors {
        if let cached = cache.object(forKey: cacheKey as NSString) {
            return cached.colors
        }

        let colors = compute(from: image)
        cache.setObject(Box(colors), forKey: cacheKey as NSString)
        return colors
    }

    // CUSTOM: coda02-port
    static func flowingColors(fromHex hex: String) -> [Color] {
        let value = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard value.count == 6, let rgb = UInt32(value, radix: 16) else {
            return flowingColors(fromHex: ArtworkColors.fallback.accentHex)
        }
        let red = CGFloat((rgb >> 16) & 0xff) / 255
        let green = CGFloat((rgb >> 8) & 0xff) / 255
        let blue = CGFloat(rgb & 0xff) / 255
        let maximum = max(red, max(green, blue))
        let minimum = min(red, min(green, blue))
        let delta = maximum - minimum
        var hue: CGFloat = 0
        if delta > 0 {
            if red == maximum { hue = (green - blue) / delta }
            else if green == maximum { hue = 2 + (blue - red) / delta }
            else { hue = 4 + (red - green) / delta }
            hue /= 6
            if hue < 0 { hue += 1 }
        }
        let saturation = maximum == 0 ? 0 : delta / maximum
        let brightness = maximum
        let primary = Color(hue: hue, saturation: min(saturation * 1.15, 0.86),
                            brightness: min(max(brightness, 0.45), 0.86))
        let secondary = Color(hue: (hue + 0.055).truncatingRemainder(dividingBy: 1),
                              saturation: min(saturation * 1.05, 0.82),
                              brightness: min(max(brightness * 0.52, 0.14), 0.32))
        let third = Color(hue: (hue + 0.12).truncatingRemainder(dividingBy: 1),
                          saturation: min(saturation * 0.82, 0.72),
                          brightness: min(max(brightness * 0.72, 0.22), 0.48))
        let fourth = Color(hue: (hue + 0.2).truncatingRemainder(dividingBy: 1),
                           saturation: min(saturation * 0.7, 0.68),
                           brightness: min(max(brightness * 0.58, 0.18), 0.42))
        return [primary, secondary, third, fourth]
    }

    private static func compute(from image: PlatformImage) -> ArtworkColors {
        guard let cgImage = image.cgImageRef else { return .fallback }
        let size = 10
        let bytesPerPixel = 4
        let bytesPerRow = bytesPerPixel * size
        let bitsPerComponent = 8
        var rawData = [UInt8](repeating: 0, count: size * size * bytesPerPixel)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue

        guard let context = CGContext(
            data: &rawData,
            width: size,
            height: size,
            bitsPerComponent: bitsPerComponent,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else { return .fallback }

        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: size, height: size))

        var samples: [(h: CGFloat, s: CGFloat, b: CGFloat, weight: CGFloat)] = []
        for y in 0..<size {
            for x in 0..<size {
                let offset = (y * size + x) * bytesPerPixel
                let r = CGFloat(rawData[offset]) / 255.0
                let g = CGFloat(rawData[offset + 1]) / 255.0
                let b_val = CGFloat(rawData[offset + 2]) / 255.0
                let a = CGFloat(rawData[offset + 3]) / 255.0
                guard a > 0.1 else { continue }

                // Convert RGB to HSB
                let maxC = max(r, max(g, b_val))
                let minC = min(r, min(g, b_val))
                let delta = maxC - minC

                var h: CGFloat = 0
                let s: CGFloat = maxC == 0 ? 0 : delta / maxC
                let b: CGFloat = maxC

                if delta > 0.00001 {
                    if r == maxC {
                        h = (g - b_val) / delta
                    } else if g == maxC {
                        h = 2 + (b_val - r) / delta
                    } else {
                        h = 4 + (r - g) / delta
                    }
                    h /= 6.0
                    if h < 0 { h += 1.0 }
                }

                // Weight vivid mid-brightness pixels highest.
                let weight = s * (1 - abs(b - 0.55))
                samples.append((h, s, b, max(weight, 0.01)))
            }
        }
        guard !samples.isEmpty else { return .fallback }

        // Dominant hue = weighted circular mean.
        var sinSum: CGFloat = 0, cosSum: CGFloat = 0, weightSum: CGFloat = 0
        var satSum: CGFloat = 0, brightSum: CGFloat = 0
        for sample in samples {
            let angle = sample.h * 2 * .pi
            sinSum += sin(angle) * sample.weight
            cosSum += cos(angle) * sample.weight
            satSum += sample.s * sample.weight
            brightSum += sample.b * sample.weight
            weightSum += sample.weight
        }
        var hue = atan2(sinSum, cosSum) / (2 * .pi)
        if hue < 0 { hue += 1 }
        let saturation = min(satSum / weightSum * 1.15, 0.72)
        let brightness = brightSum / weightSum

        let primary = Color(hue: hue, saturation: saturation,
                            brightness: min(max(brightness, 0.32), 0.5))
        let secondary = Color(hue: (hue + 0.06).truncatingRemainder(dividingBy: 1),
                              saturation: min(saturation * 1.1, 0.8),
                              brightness: min(max(brightness * 0.5, 0.12), 0.26))
        let accentHex = Self.hexColor(hue: hue, saturation: saturation, brightness: brightness)
        return ArtworkColors(primary: primary, secondary: secondary, accentHex: accentHex)
    }

    // CUSTOM: coda02-port
    private static func hexColor(hue: CGFloat, saturation: CGFloat, brightness: CGFloat) -> String {
        let hue = hue * 6
        let sector = Int(hue)
        let fraction = hue - CGFloat(sector)
        let p = brightness * (1 - saturation)
        let q = brightness * (1 - saturation * fraction)
        let t = brightness * (1 - saturation * (1 - fraction))
        let rgb: (CGFloat, CGFloat, CGFloat)
        switch sector % 6 {
        case 0: rgb = (brightness, t, p)
        case 1: rgb = (q, brightness, p)
        case 2: rgb = (p, brightness, t)
        case 3: rgb = (p, q, brightness)
        case 4: rgb = (t, p, brightness)
        default: rgb = (brightness, p, q)
        }
        return String(format: "%02X%02X%02X",
                      Int(round(rgb.0 * 255)), Int(round(rgb.1 * 255)), Int(round(rgb.2 * 255)))
    }
}
