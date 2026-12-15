// CUSTOM: folia-mod-port
import CryptoKit
import Foundation

enum FoliaModArchiveError: LocalizedError {
    case invalidPackage
    case missingManifest
    case invalidManifest
    case invalidID
    case invalidVersion
    case digestMismatch
    case unsupportedRuntime

    var errorDescription: String? {
        switch self {
        case .invalidPackage: return "不是有效的 Folia 模组压缩包"
        case .missingManifest: return "模组包中没有 mod.json"
        case .invalidManifest: return "mod.json 格式无效"
        case .invalidID: return "模组 id 无效"
        case .invalidVersion: return "模组版本号无效"
        case .digestMismatch: return "模组包 SHA-256 与市场目录不一致"
        case .unsupportedRuntime: return "该模组运行时依赖 Folia Electron，不受 Coda 原生插件框架支持"
        }
    }
}

enum FoliaModArchive {
    static func staged(_ data: Data, expectedSHA256: String? = nil,
                       expectedDigest: String? = nil) throws -> (directory: URL, manifest: FoliaModManifest, digest: String) {
        if let expectedSHA256, !expectedSHA256.isEmpty {
            let actual = Data(SHA256.hash(data: data)).hexString
            guard actual.lowercased() == expectedSHA256.lowercased() else { throw FoliaModArchiveError.digestMismatch }
        }

        let staging = CodaPaths.applicationSupport
            .appendingPathComponent("folia-mod-staging", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
        do {
            try PluginArchive.extract(data, to: staging)
        } catch {
            throw FoliaModArchiveError.invalidPackage
        }

        guard let manifestURL = findManifest(in: staging) else {
            throw FoliaModArchiveError.missingManifest
        }
        let manifest: FoliaModManifest
        do {
            manifest = try JSONDecoder().decode(FoliaModManifest.self, from: try Data(contentsOf: manifestURL))
        } catch {
            throw FoliaModArchiveError.invalidManifest
        }
        guard !manifest.id.isEmpty,
              manifest.id.unicodeScalars.allSatisfy({
                  ("a"..."z").contains($0) || ("0"..."9").contains($0) || $0 == "-"
              }) else {
            throw FoliaModArchiveError.invalidID
        }
        guard SemanticVersion(manifest.version) != nil else {
            throw FoliaModArchiveError.invalidVersion
        }
        let digest = try PluginArchive.digest(of: staging)
        if let expectedDigest, !expectedDigest.isEmpty {
            guard digest.lowercased() == expectedDigest.lowercased() else {
                throw FoliaModArchiveError.digestMismatch
            }
        }
        return (staging, manifest, digest)
    }

    static func findManifest(in directory: URL) -> URL? {
        if FileManager.default.fileExists(atPath: directory.appendingPathComponent("mod.json").path) {
            return directory.appendingPathComponent("mod.json")
        }
        let enumerator = FileManager.default.enumerator(at: directory, includingPropertiesForKeys: [.isRegularFileKey])
        while let url = enumerator?.nextObject() as? URL {
            if url.lastPathComponent == "mod.json" { return url }
        }
        return nil
    }

    static func install(_ staged: (directory: URL, manifest: FoliaModManifest, digest: String)) throws -> URL {
        let root = CodaPaths.applicationSupport.appendingPathComponent("folia-mods", isDirectory: true)
        let target = root.appendingPathComponent(staged.manifest.id, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        if FileManager.default.fileExists(atPath: target.path) {
            try FileManager.default.removeItem(at: target)
        }
        try FileManager.default.moveItem(at: staged.directory, to: target)
        return target
    }

    static func remove(_ id: String) throws {
        let target = CodaPaths.applicationSupport
            .appendingPathComponent("folia-mods", isDirectory: true)
            .appendingPathComponent(id, isDirectory: true)
        if FileManager.default.fileExists(atPath: target.path) {
            try FileManager.default.removeItem(at: target)
        }
    }
}
