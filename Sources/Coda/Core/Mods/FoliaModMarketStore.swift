// CUSTOM: folia-mod-port
import Combine
import CryptoKit
import Foundation

@MainActor
final class FoliaModMarketStore: ObservableObject {
    static let shared = FoliaModMarketStore()

    @Published private(set) var catalog: FoliaModCatalog?
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var installingIDs: Set<String> = []

    private let origin = URL(string: "https://folium-compound.cielaniska.top")!
    private let catalogURL = URL(string: "https://folium-compound.cielaniska.top/catalog.json")!
    private let cacheURL = CodaPaths.applicationSupport.appendingPathComponent("folia-mod-market-catalog.json")

    private init() {
        if let data = try? Data(contentsOf: cacheURL),
           let catalog = try? JSONDecoder().decode(FoliaModCatalog.self, from: data) {
            self.catalog = catalog
        }
    }

    func load(force: Bool = false) async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            var request = URLRequest(url: catalogURL, timeoutInterval: 15)
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                throw URLError(.badServerResponse)
            }
            guard data.count <= 8 * 1024 * 1024 else { throw URLError(.dataLengthExceedsMaximum) }
            let catalog = try JSONDecoder().decode(FoliaModCatalog.self, from: data)
            guard catalog.format == "folium-market-catalog" else { throw URLError(.cannotParseResponse) }
            self.catalog = catalog
            try? FileManager.default.createDirectory(at: cacheURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: cacheURL, options: .atomic)
            errorMessage = nil
        } catch {
            if catalog == nil { errorMessage = error.localizedDescription }
        }
    }

    func install(_ entry: FoliaModCatalogEntry) async throws {
        guard entry.download.url.scheme?.lowercased() == "https" else {
            throw FoliaModArchiveError.invalidPackage
        }
        guard installingIDs.insert(entry.id).inserted else { return }
        defer { installingIDs.remove(entry.id) }

        let (data, response) = try await URLSession.shared.data(from: entry.download.url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        if let size = entry.download.size, data.count != size {
            throw FoliaModArchiveError.digestMismatch
        }
        if let sha = entry.download.sha256 {
            let actual = Data(SHA256.hash(data: data)).hexString
            guard actual.lowercased() == sha.lowercased() else {
                throw FoliaModArchiveError.digestMismatch
            }
        }
        _ = try FoliaModManager.shared.install(
            data: data,
            origin: "market:\(origin.absoluteString)",
            expectedSHA256: entry.download.sha256,
            expectedDigest: entry.digest
        )
    }

    // CUSTOM: folia-mod-port
    func search(_ query: String, category: FoliaModMarketCategory = .all) -> [FoliaModCatalogEntry] {
        let normalized = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return catalog?.mods.filter { entry in
            guard category.matches(entry) else { return false }
            guard !normalized.isEmpty else { return true }
            return [
                entry.id,
                entry.name,
                entry.author,
                entry.description,
                entry.category,
                entry.kind,
                entry.origin,
                entry.channel,
            ].compactMap { $0 }.joined(separator: "\n").lowercased().contains(normalized)
                || (entry.tags ?? []).contains { $0.lowercased().contains(normalized) }
                || (entry.permissions ?? []).contains { $0.lowercased().contains(normalized) }
        } ?? []
    }

    func loadReadme(_ entry: FoliaModCatalogEntry) async -> String? {
        guard let url = entry.readme else { return nil }
        guard url.scheme?.lowercased() == "https" else { return nil }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            guard data.count <= 256 * 1024 else { return nil }
            return String(data: data, encoding: .utf8)
        } catch {
            return nil
        }
    }
}
