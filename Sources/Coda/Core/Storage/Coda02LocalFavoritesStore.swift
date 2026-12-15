// CUSTOM: coda02-port
import Combine
import Foundation

@MainActor
final class Coda02LocalFavoritesStore: ObservableObject {
    static let shared = Coda02LocalFavoritesStore()
    @Published private(set) var tracks: [Track] = []
    @Published private(set) var loadError: String?
    private let storageURL: URL

    init(storageURL: URL = CodaPaths.applicationSupport.appendingPathComponent("local-favorites.json")) {
        self.storageURL = storageURL
        reload()
    }

    func reload() {
        guard FileManager.default.fileExists(atPath: storageURL.path) else { tracks = []; loadError = nil; return }
        do {
            tracks = try JSONDecoder().decode([Track].self, from: Data(contentsOf: storageURL))
            loadError = nil
        } catch { loadError = error.localizedDescription }
    }

    func contains(_ track: Track) -> Bool {
        tracks.contains(where: { $0.identityKey == track.identityKey })
    }

    func toggle(_ track: Track) throws {
        var updated = tracks
        if let index = updated.firstIndex(where: { $0.identityKey == track.identityKey }) {
            updated.remove(at: index)
        } else {
            updated.insert(track, at: 0)
        }
        try save(updated)
    }

    func add(contentsOf additions: [Track]) throws {
        var updated = tracks
        for track in additions.reversed() where !updated.contains(where: { $0.identityKey == track.identityKey }) {
            updated.insert(track, at: 0)
        }
        try save(updated)
    }

    func remove(_ track: Track) throws {
        let remaining = tracks.filter { (favorite: Track) -> Bool in
            favorite.identityKey != track.identityKey
        }
        try save(remaining)
    }

    private func save(_ updated: [Track]) throws {
        try FileManager.default.createDirectory(at: storageURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(updated).write(to: storageURL, options: .atomic)
        tracks = updated
        loadError = nil
    }
}