// CUSTOM: coda02-port
import CodaGzip
import Foundation
import SwiftUI
import UniformTypeIdentifiers

struct LXMCTrackReference: Equatable, Sendable {
    let name: String
    let singer: String
    let id: String?
    let source: String?
    let durationMS: Int?
    let meta: LXMCTrackMetadata

    init(name: String, singer: String, id: String? = nil, source: String? = nil,
         durationMS: Int? = nil, meta: LXMCTrackMetadata = .init()) {
        self.name = name
        self.singer = singer
        self.id = id
        self.source = source
        self.durationMS = durationMS
        self.meta = meta
    }

    func matches(_ track: Track) -> Bool {
        let wantedName = Self.normalized(name)
        guard !wantedName.isEmpty,
              ([track.name] + track.alias + track.transNames).contains(where: { Self.normalized($0) == wantedName }) else {
            return false
        }
        let wantedArtists = singer.components(separatedBy: CharacterSet(charactersIn: "/、,，;；&|"))
            .map(Self.normalized).filter { !$0.isEmpty }
        guard !wantedArtists.isEmpty else { return true }
        return track.artists.contains { artist in
            let candidate = Self.normalized(artist.name)
            return wantedArtists.contains { $0 == candidate || $0.contains(candidate) || candidate.contains($0) }
        }
    }

    var localFavoriteTrack: Track? {
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, hasCompleteInformation else { return nil }
        let artists = singer.components(separatedBy: CharacterSet(charactersIn: "/、,，;；&|"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }.map { ArtistRef(id: 0, name: $0) }
        let album = AlbumRef(id: 0, name: meta.albumName ?? "", picUrl: meta.picURL)
        if let song = providerSong(title: title) {
            return Track(id: song.id, song: song, artists: artists, album: album)
        }
        return Track(localID: localIdentity, name: title, artists: artists, album: album,
                     durationMS: durationMS ?? 0)
    }

    private var hasCompleteInformation: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && (!singer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || sourceIdentifier != nil)
    }

    private var sourceIdentifier: String? {
        [id, meta.songID, meta.id, meta.hash, meta.strMediaMid]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty && $0.lowercased() != "local:" }
    }

    private var localIdentity: String {
        let source = source?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? "unknown"
        let sourceID = sourceIdentifier
        if source == "local", let sourceID {
            let localID = sourceID.lowercased().hasPrefix("local:")
                ? String(sourceID.dropFirst("local:".count)) : sourceID
            if !localID.isEmpty { return localID }
        }
        if let sourceID { return "\(source):\(sourceID)" }
        return "\(source):\(name):\(singer):\(meta.albumName ?? "")"
    }

    private static func normalized(_ value: String) -> String {
        value.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .filter { $0.isLetter || $0.isNumber }
    }

    private func providerSong(title: String) -> ProviderSong? {
        let source = source?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let cover = meta.picURL.flatMap(URL.init(string:))
        let numericID = [id, meta.id, meta.songID].compactMap { $0.flatMap(Int.init) }
            .first(where: { $0 > 0 })
            ?? ExternalPluginTrackReference.localTrackID(pluginID: "lxmc-local", remoteID: localIdentity)
        let artistNames = singer.components(separatedBy: CharacterSet(charactersIn: "/、,，;；&|"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }.joined(separator: " / ")
        let duration = TimeInterval(durationMS ?? 0) / 1000

        switch source {
        case "wy", "netease":
            guard let trackID = LXMCPlaylistArchive.neteaseTrackID(for: self) else { return nil }
            return ProviderSong(id: trackID, name: title, artists: artistNames, album: meta.albumName ?? "",
                                coverURL: cover, duration: duration, source: .netease)
        case "tx", "qq":
            guard let mid = [meta.strMediaMid, id, meta.songID, meta.id].compactMap({
                $0?.trimmingCharacters(in: .whitespacesAndNewlines)
            }).first(where: { !$0.isEmpty && !$0.lowercased().hasPrefix("local:") }) else { return nil }
            return ProviderSong(id: numericID, name: title, artists: artistNames, album: meta.albumName ?? "",
                                coverURL: cover, duration: duration, source: .qq, qqMid: mid)
        case "kg", "kugou":
            guard let hash = [meta.hash, id, meta.songID].compactMap({
                $0?.trimmingCharacters(in: .whitespacesAndNewlines)
            }).first(where: { !$0.isEmpty && !$0.lowercased().hasPrefix("local:") }) else { return nil }
            return ProviderSong(id: numericID, name: title, artists: artistNames, album: meta.albumName ?? "",
                                coverURL: cover, duration: duration, source: .kugou, kugouHash: hash)
        case "qs", "qishui":
            guard let trackID = [meta.songID, id, meta.id].compactMap({
                $0?.trimmingCharacters(in: .whitespacesAndNewlines)
            }).first(where: { !$0.isEmpty && !$0.lowercased().hasPrefix("local:") == false }) else { return nil }
            return ProviderSong(id: numericID, name: title, artists: artistNames, album: meta.albumName ?? "",
                                coverURL: cover, duration: duration, source: .qishui,
                                qishui: QishuiTrackReference(trackID: trackID))
        case "bd", "bodian":
            guard let musicID = [meta.songID, id, meta.id].compactMap({
                $0?.trimmingCharacters(in: .whitespacesAndNewlines)
            }).first(where: { !$0.isEmpty && !$0.lowercased().hasPrefix("local:") == false }) else { return nil }
            return ProviderSong(id: numericID, name: title, artists: artistNames, album: meta.albumName ?? "",
                                coverURL: cover, duration: duration, source: .bodian,
                                bodian: BodianTrackReference(musicID: musicID))
        default:
            return nil
        }
    }
}

struct LXMCTrackMetadata: Equatable, Sendable {
    let id: String?
    let songID: String?
    let hash: String?
    let strMediaMid: String?
    let copyrightID: String?
    let picURL: String?
    let albumName: String?

    init(id: String? = nil, songID: String? = nil, hash: String? = nil,
         strMediaMid: String? = nil, copyrightID: String? = nil,
         picURL: String? = nil, albumName: String? = nil) {
        self.id = id
        self.songID = songID
        self.hash = hash
        self.strMediaMid = strMediaMid
        self.copyrightID = copyrightID
        self.picURL = picURL
        self.albumName = albumName
    }
}

struct LXMCPlaylistContents: Equatable, Sendable {
    let name: String?
    let tracks: [LXMCTrackReference]
}

enum LXMCPlaylistArchiveError: LocalizedError {
    case invalidFile, unsupportedFormat(String), emptyPlaylist, tooManyTracks, fileTooLarge, compressionFailed

    var errorDescription: String? {
        switch self {
        case .invalidFile: return "LXMC 文件无效或已损坏"
        case .unsupportedFormat(let type): return "不支持的洛雪歌单格式：\(type)"
        case .emptyPlaylist: return "洛雪歌单中没有可导入的歌曲"
        case .tooManyTracks: return "歌单歌曲数量超出导入上限"
        case .fileTooLarge: return "LXMC 文件过大"
        case .compressionFailed: return "无法生成 LXMC 文件"
        }
    }
}

enum LXMCPlaylistArchive {
    private static let maximumArchiveSize = 32 * 1024 * 1024
    private static let maximumJSONSize = 64 * 1024 * 1024
    private static let maximumTrackCount = 5_000

    static func decode(fileAt url: URL) throws -> [LXMCTrackReference] {
        try decodeContents(fileAt: url).tracks
    }

    static func decodeContents(fileAt url: URL) throws -> LXMCPlaylistContents {
        if let fileSize = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
           fileSize > maximumArchiveSize { throw LXMCPlaylistArchiveError.fileTooLarge }
        return try decodeContents(Data(contentsOf: url, options: .mappedIfSafe))
    }

    static func decodeContents(_ fileData: Data) throws -> LXMCPlaylistContents {
        guard !fileData.isEmpty, fileData.count <= maximumArchiveSize else {
            throw fileData.isEmpty ? LXMCPlaylistArchiveError.invalidFile : .fileTooLarge
        }
        let jsonData = try unpack(fileData)
        guard let root = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
              let type = root["type"] as? String else { throw LXMCPlaylistArchiveError.invalidFile }
        let playlists: [[String: Any]]
        switch type {
        case "playListPart_v2", "playListPart":
            guard let playlist = root["data"] as? [String: Any] else { throw LXMCPlaylistArchiveError.invalidFile }
            playlists = [playlist]
        case "playList_v2", "playList":
            guard let values = root["data"] as? [[String: Any]] else { throw LXMCPlaylistArchiveError.invalidFile }
            playlists = values
        case "playlist":
            guard let playlist = root["data"] as? [String: Any] else { throw LXMCPlaylistArchiveError.invalidFile }
            playlists = [playlist]
        default:
            throw LXMCPlaylistArchiveError.unsupportedFormat(type)
        }

        var tracks: [LXMCTrackReference] = []
        var playlistName: String?
        for playlist in playlists {
            if playlistName == nil, let name = playlist["name"] as? String {
                let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { playlistName = trimmed }
            }
            guard let entries = playlist["list"] as? [[String: Any]] else {
                throw LXMCPlaylistArchiveError.invalidFile
            }
            guard entries.count <= maximumTrackCount - tracks.count else {
                throw LXMCPlaylistArchiveError.tooManyTracks
            }
            tracks.append(contentsOf: entries.compactMap { entry in
                guard let name = entry["name"] as? String,
                      !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
                let metadata = entry["meta"] as? [String: Any] ?? [:]
                let album = entry["album"] as? [String: Any]
                let artists = (entry["artists"] as? [[String: Any]])?
                    .compactMap { stringValue($0["name"]) }.joined(separator: " / ")
                return LXMCTrackReference(
                    name: name,
                    singer: stringValue(entry["singer"]) ?? stringValue(entry["artist"]) ?? artists ?? "",
                    id: stringValue(entry["id"]),
                    source: entry["source"] as? String,
                    durationMS: durationMilliseconds(entry["interval"]) ?? durationMilliseconds(entry["duration"]),
                    meta: LXMCTrackMetadata(
                        id: stringValue(metadata["id"]),
                        songID: stringValue(metadata["songId"]),
                        hash: stringValue(metadata["hash"]),
                        strMediaMid: stringValue(metadata["strMediaMid"]),
                        copyrightID: stringValue(metadata["copyrightId"]) ?? stringValue(metadata["copyrightID"]),
                        picURL: stringValue(metadata["picUrl"]) ?? stringValue(entry["picUrl"]) ?? stringValue(album?["picUrl"]),
                        albumName: stringValue(metadata["albumName"]) ?? stringValue(album?["name"]) ?? stringValue(entry["album"])
                    )
                )
            })
        }
        guard !tracks.isEmpty else { throw LXMCPlaylistArchiveError.emptyPlaylist }
        return LXMCPlaylistContents(name: playlistName, tracks: tracks)
    }

    static func encode(playlistID: Int, name: String, tracks: [Track]) throws -> Data {
        guard tracks.count <= maximumTrackCount else { throw LXMCPlaylistArchiveError.tooManyTracks }
        let payload: [String: Any] = [
            "type": "playListPart_v2",
            "data": ["id": String(playlistID), "name": name, "list": tracks.map(exportTrack)],
        ]
        guard let jsonData = try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]) else {
            throw LXMCPlaylistArchiveError.compressionFailed
        }
        guard jsonData.count <= maximumJSONSize else { throw LXMCPlaylistArchiveError.fileTooLarge }
        let capacity = min(jsonData.count + jsonData.count / 1_000 + 128, maximumArchiveSize)
        var archive = Data(count: capacity)
        var written = 0
        let status = jsonData.withUnsafeBytes { source in
            archive.withUnsafeMutableBytes { destination in
                coda_gzip_compress(source.bindMemory(to: UInt8.self).baseAddress,
                                   source.count, destination.bindMemory(to: UInt8.self).baseAddress,
                                   destination.count, &written)
            }
        }
        guard status == 0, written > 0 else { throw LXMCPlaylistArchiveError.compressionFailed }
        archive.removeSubrange(written..<archive.count)
        return archive
    }

    static func filename(for playlistName: String) -> String {
        let safe = playlistName.components(separatedBy: CharacterSet(charactersIn: "\\/:*?\"<>|"))
            .joined(separator: "_").trimmingCharacters(in: .whitespacesAndNewlines)
        return "lx_list_part_\(safe.isEmpty ? "playlist" : safe)"
    }

    static func neteaseTrackID(for reference: LXMCTrackReference) -> Int? {
        guard let source = reference.source?.lowercased(), source == "wy" || source == "netease" else { return nil }
        for value in [reference.id, reference.meta.songID, reference.meta.id].compactMap({ $0 }) {
            guard !value.lowercased().hasPrefix("local:"), let id = Int(value), id > 0 else { continue }
            return id
        }
        return nil
    }

    private static func stringValue(_ value: Any?) -> String? {
        if let value = value as? String {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        return (value as? NSNumber)?.stringValue
    }

    private static func durationMilliseconds(_ value: Any?) -> Int? {
        if let number = value as? NSNumber {
            let raw = number.doubleValue
            let milliseconds = raw > 10_000 ? raw : raw * 1_000
            guard milliseconds.isFinite, milliseconds >= 0, milliseconds < Double(Int.max) else { return nil }
            return Int(milliseconds.rounded())
        }
        guard let raw = value as? String else { return nil }
        let parts = raw.split(separator: ":", omittingEmptySubsequences: false)
        if (2...3).contains(parts.count), let last = Double(parts.last ?? ""), last >= 0 {
            let leading = parts.dropLast().compactMap { value in Int(value) }
            guard leading.count == parts.count - 1 else { return nil }
            let leadingSeconds = leading.reduce(0.0) { partial, value in
                partial * 60 + Double(value)
            }
            let seconds = leadingSeconds * 60 + last
            return Int((seconds * 1_000).rounded())
        }
        guard let number = Double(raw), number.isFinite, number >= 0 else { return nil }
        let milliseconds = number > 10_000 ? number : number * 1_000
        return milliseconds < Double(Int.max) ? Int(milliseconds.rounded()) : nil
    }

    private static func unpack(_ data: Data) throws -> Data {
        guard data.count >= 2, data[data.startIndex] == 0x1f, data[data.startIndex + 1] == 0x8b else {
            guard data.count <= maximumJSONSize else { throw LXMCPlaylistArchiveError.fileTooLarge }
            return data
        }
        guard data.count >= 18 else { throw LXMCPlaylistArchiveError.invalidFile }
        let trailer = Array(data.suffix(4))
        let expected = Int(UInt32(trailer[0]) | UInt32(trailer[1]) << 8
                           | UInt32(trailer[2]) << 16 | UInt32(trailer[3]) << 24)
        guard expected > 0, expected <= maximumJSONSize else { throw LXMCPlaylistArchiveError.invalidFile }
        var output = Data(count: expected)
        var written = 0
        let status = data.withUnsafeBytes { source in
            output.withUnsafeMutableBytes { destination in
                coda_gzip_decompress(source.bindMemory(to: UInt8.self).baseAddress,
                                     source.count, destination.bindMemory(to: UInt8.self).baseAddress,
                                     destination.count, &written)
            }
        }
        guard status == 0, written == expected else { throw LXMCPlaylistArchiveError.invalidFile }
        return output
    }

    private static func exportTrack(_ track: Track) -> [String: Any] {
        var source = "wy"
        var songID = String(track.id)
        var metadata: [String: Any] = [
            "songId": songID, "albumName": track.album.name,
            "qualitys": [String](), "_qualitys": [String: Any](),
        ]
        if let localID = track.localID {
            source = "local"
            songID = "local:\(localID)"
            metadata["id"] = songID
        }
        if let cover = track.platformSong?.coverURL?.absoluteString ?? track.album.picUrl {
            metadata["picUrl"] = cover
        }
        if let song = track.platformSong {
            switch song.source {
            case .netease: source = "wy"; songID = String(song.id)
            case .qq:
                source = "tx"; songID = String(song.id)
                if let mid = song.qq?.mid { metadata["strMediaMid"] = mid }
            case .kugou:
                source = "kg"; songID = song.kugou?.hash ?? String(song.id)
                metadata["hash"] = songID
            case .qishui:
                source = "qs"; songID = song.qishui?.trackID ?? String(song.id)
            case .bodian:
                source = "bd"; songID = song.bodian?.musicID ?? String(song.id)
            default:
                source = song.source.rawValue
                songID = String(song.id)
            }
        }
        metadata["songId"] = songID
        let seconds = max(0, Int(track.duration.rounded()))
        return [
            "id": songID, "name": track.name, "singer": track.artistNames,
            "source": source, "interval": String(format: "%02d:%02d", seconds / 60, seconds % 60),
            "meta": metadata,
        ]
    }
}

struct LXMCImportSummary: Sendable {
    let imported: Int
    let localOnly: Int
    let skippedIncomplete: Int
}

enum LXMCPlaylistImportError: LocalizedError {
    case noCompleteTracks
    var errorDescription: String? { "清单中没有可识别的完整歌曲信息" }
}

enum LXMCPlaylistImporter {
    @MainActor
    static func addToLocalFavorites(_ tracks: [LXMCTrackReference],
                                    store: Coda02LocalFavoritesStore,
                                    progress: @escaping @MainActor (Int, Int) -> Void) throws -> LXMCImportSummary {
        var localTracks: [Track] = []
        for (index, reference) in tracks.enumerated() {
            if let track = reference.localFavoriteTrack { localTracks.append(track) }
            progress(index + 1, tracks.count)
        }
        guard !localTracks.isEmpty else { throw LXMCPlaylistImportError.noCompleteTracks }
        try store.add(contentsOf: localTracks)
        return LXMCImportSummary(imported: localTracks.count,
                                 localOnly: localTracks.filter(\.isLocalOnly).count,
                                 skippedIncomplete: tracks.count - localTracks.count)
    }
}

extension UTType {
    static var lxmc: UTType { UTType(filenameExtension: "lxmc", conformingTo: .data) ?? .data }
}

struct LXMCFileDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.lxmc] }
    let data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
