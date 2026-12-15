// CUSTOM: folia-mod-port
import Foundation

@MainActor
enum FoliaModSourceAdapter {
    private static let aliases: [String: MusicProvider] = [
        "netease": .netease,
        "qq": .qq,
        "kugou": .kugou,
        "qishui": .qishui,
        "bodian": .bodian,
    ]

    static func provider(for sourceID: String) -> MusicProvider? {
        aliases[sourceID]
    }

    static func providers(in manifest: FoliaModManifest) -> [MusicProvider] {
        var result: [MusicProvider] = []
        var seen = Set<MusicProvider>()
        for source in manifest.sources ?? [] {
            if let provider = provider(for: source.id), seen.insert(provider).inserted {
                result.append(provider)
            }
        }
        return result
    }

    static func restoreLogin(for provider: MusicProvider) {
        guard provider == AccountStore.shared.provider else { return }
        Task { await AccountStore.shared.changeProvider(provider) }
    }

    static func restoreLogins(in manifest: FoliaModManifest) {
        for provider in providers(in: manifest) {
            restoreLogin(for: provider)
        }
    }
}
