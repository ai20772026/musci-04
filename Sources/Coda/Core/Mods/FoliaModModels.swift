// CUSTOM: folia-mod-port
import Foundation

struct FoliaLocalizedText: Codable, Hashable, Sendable {
    var values: [String: String]

    init(values: [String: String]) {
        self.values = values
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let text = try? container.decode(String.self) {
            values = ["": text]
        } else {
            values = try container.decode([String: String].self)
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        if values.count == 1, let text = values[""] {
            try container.encode(text)
        } else {
            try container.encode(values)
        }
    }

    var localized: String {
        for language in Locale.preferredLanguages {
            if let text = values[language] { return text }
            let base = language.split(separator: "-").first.map(String.init) ?? language
            if let text = values.first(where: { $0.key == base || $0.key.hasPrefix(base + "-") })?.value { return text }
        }
        return values[""] ?? values["zh-CN"] ?? values.sorted { $0.key < $1.key }.first?.value ?? ""
    }
}

struct FoliaModSourceManifest: Codable, Hashable, Sendable {
    struct Name: Codable, Hashable, Sendable {
        var zhCN: String?
        var en: String?
        var inLang: String?
        var vi: String?
        var raw: String?

        init(zhCN: String? = nil, en: String? = nil, inLang: String? = nil,
             vi: String? = nil, raw: String? = nil) {
            self.zhCN = zhCN
            self.en = en
            self.inLang = inLang
            self.vi = vi
            self.raw = raw
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let text = try? container.decode(String.self) {
                raw = text
            } else {
                let object = try container.decode([String: String].self)
                zhCN = object["zh-CN"]
                en = object["en"]
                inLang = object["in"]
                vi = object["vi"]
            }
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.singleValueContainer()
            if let zhCN, let en, zhCN != "", en != "" {
                try container.encode([
                    "zh-CN": zhCN,
                    "en": en,
                    "in": inLang,
                    "vi": vi,
                ].compactMapValues { $0 })
            } else if let raw {
                try container.encode(raw)
            } else if let zhCN {
                try container.encode(zhCN)
            }
        }

        var localized: String {
            for language in Locale.preferredLanguages {
                if language.hasPrefix("zh") { if let zhCN { return zhCN } }
                if language.hasPrefix("en"), let en { return en }
                if language.hasPrefix("vi"), let vi { return vi }
            }
            return zhCN ?? en ?? raw ?? ""
        }
    }

    var id: String
    var name: Name
    var requires: [String]?
    var keepForMatching: Bool?
    var offByDefault: Bool?
    var enableNotice: Name?
}

struct FoliaModManifest: Codable, Hashable, Sendable {
    var folium: Int
    var id: String
    var name: FoliaLocalizedText
    var version: String
    var author: String?
    var description: FoliaLocalizedText?
    var main: String?
    var client: String?
    var locales: String?
    var assets: String?
    var permissions: [String]?
    var sources: [FoliaModSourceManifest]?
    var repository: String?
    var bugs: String?
    var depends: [String]?
    var folia: String?
}

struct FoliaModCatalogEntry: Codable, Identifiable, Hashable, Sendable {
    struct Owner: Codable, Hashable, Sendable {
        var login: String?
        var url: String?
    }

    struct Download: Codable, Hashable, Sendable {
        var url: URL
        var sha256: String?
        var size: Int?
        var version: String?
    }

    struct Preview: Codable, Hashable, Sendable {
        var url: URL?
        var width: Int?
        var height: Int?
    }

    var id: String
    var name: String?
    var version: String?
    var author: String?
    var description: String?
    var origin: String?
    var channel: String?
    var kind: String?
    var category: String?
    var tags: [String]?
    var permissions: [String]?
    // CUSTOM: folia-mod-port
    var experimental: [String]?
    var embedOrigins: [String]?
    var depends: [String]?
    var folia: String?
    var digest: String?
    var download: Download
    var preview: Preview?
    var owners: [Owner]?
    var repository: URL?
    var bugs: URL?
    var readme: URL?
    var updatedAt: String?
}

struct FoliaModCatalog: Codable, Hashable, Sendable {
    struct Category: Codable, Hashable, Sendable {
        struct Label: Codable, Hashable, Sendable {
            var zhCN: String?
            var en: String?

            enum CodingKeys: String, CodingKey {
                case zhCN = "zh-CN"
                case en
            }
        }

        var id: String
        var label: Label
    }

    var format: String
    var version: Int?
    var mods: [FoliaModCatalogEntry]
    var categories: [Category]?
}

// CUSTOM: folia-mod-port
enum FoliaModMarketCategory: String, CaseIterable, Identifiable, Sendable {
    case all
    case lyrics
    case animation
    case lyricsDisplay
    case playbackQueue
    case audioInterface
    case backgroundWallpaper
    case systemIntegration
    case dataStatistics
    case aiDevSample
    case source
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "全部"
        case .lyrics: return "歌词"
        case .animation: return "动画"
        case .lyricsDisplay: return "歌词显示"
        case .playbackQueue: return "播放与队列"
        case .audioInterface: return "音效界面与交互"
        case .backgroundWallpaper: return "背景与壁纸"
        case .systemIntegration: return "系统集成"
        case .dataStatistics: return "数据与统计"
        case .aiDevSample: return "AI开发样例"
        case .source: return "音源"
        case .other: return "其他"
        }
    }

    func matches(_ entry: FoliaModCatalogEntry) -> Bool {
        guard self != .all else { return true }
        let values = ([entry.category, entry.kind].compactMap { $0 } + (entry.tags ?? []))
            .map { $0.lowercased() }
            .joined(separator: " ")
        let keywords: [String]
        switch self {
        case .all: return true
        case .lyrics: keywords = ["歌词", "lyric"]
        case .animation: keywords = ["动画", "animation", "motion"]
        case .lyricsDisplay: keywords = ["歌词显示", "lyrics display", "lyric-display"]
        case .playbackQueue: keywords = ["播放", "队列", "playback", "queue"]
        case .audioInterface: keywords = ["音效", "界面", "交互", "audio", "ui", "interaction"]
        case .backgroundWallpaper: keywords = ["背景", "壁纸", "background", "wallpaper"]
        case .systemIntegration: keywords = ["系统", "集成", "system", "integration"]
        case .dataStatistics: keywords = ["数据", "统计", "data", "statistics"]
        case .aiDevSample: keywords = ["ai", "开发", "样例", "dev", "sample"]
        case .source: keywords = ["音源", "source"]
        case .other: return values.isEmpty || !FoliaModMarketCategory.allCases.dropFirst().contains {
            $0 != .other && $0.matches(entry)
        }
        }
        return keywords.contains(where: values.contains)
    }
}

struct InstalledFoliaMod: Codable, Identifiable, Hashable, Sendable {
    var id: String
    var manifest: FoliaModManifest
    var digest: String
    var origin: String
    var installedAt: Date
    var isEnabled: Bool
}
