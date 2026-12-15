// CUSTOM: folia-mod-port
import Combine
import CryptoKit
import Foundation

@MainActor
final class FoliaModManager: ObservableObject {
    static let shared = FoliaModManager()

    @Published private(set) var mods: [InstalledFoliaMod] = []
    @Published private(set) var loadError: String?

    private let registryURL = CodaPaths.applicationSupport.appendingPathComponent("folia-mod-registry.json")

    private init() {
        reload()
        for mod in mods where mod.isEnabled {
            FoliaModSourceAdapter.restoreLogins(in: mod.manifest)
        }
    }

    func reload() {
        guard let data = try? Data(contentsOf: registryURL),
              let saved = try? JSONDecoder().decode([InstalledFoliaMod].self, from: data) else {
            mods = []
            loadError = nil
            return
        }
        mods = saved.filter { manifestDirectory(of: $0.id) != nil }
        loadError = nil
    }

    func manifestDirectory(of id: String) -> URL? {
        let root = CodaPaths.applicationSupport.appendingPathComponent("folia-mods", isDirectory: true)
            .appendingPathComponent(id, isDirectory: true)
        guard FileManager.default.fileExists(atPath: root.path),
              FoliaModArchive.findManifest(in: root) != nil else { return nil }
        return root
    }

    func install(data: Data, origin: String, expectedSHA256: String? = nil,
                 expectedDigest: String? = nil) throws -> InstalledFoliaMod {
        let staged = try FoliaModArchive.staged(data, expectedSHA256: expectedSHA256,
                                                expectedDigest: expectedDigest)
        let target = try FoliaModArchive.install(staged)
        var updated = mods.filter { $0.id != staged.manifest.id }
        let mod = InstalledFoliaMod(
            id: staged.manifest.id,
            manifest: staged.manifest,
            digest: staged.digest,
            origin: origin,
            installedAt: Date(),
            isEnabled: false
        )
        updated.insert(mod, at: 0)
        try save(updated)
        return mod
    }

    func setEnabled(_ id: String, enabled: Bool) throws {
        guard let index = mods.firstIndex(where: { $0.id == id }) else { return }
        mods[index].isEnabled = enabled
        try save(mods)
        if enabled {
            FoliaModSourceAdapter.restoreLogins(in: mods[index].manifest)
        }
    }

    func remove(_ id: String) throws {
        try FoliaModArchive.remove(id)
        try save(mods.filter { $0.id != id })
    }

    func adaptedProviders() -> [MusicProvider] {
        var seen = Set<MusicProvider>()
        return mods.filter(\.isEnabled).flatMap { FoliaModSourceAdapter.providers(in: $0.manifest) }
            .filter { seen.insert($0).inserted }
    }

    private func save(_ updated: [InstalledFoliaMod]) throws {
        try FileManager.default.createDirectory(at: registryURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(updated).write(to: registryURL, options: .atomic)
        mods = updated
        loadError = nil
    }
}
