import Foundation
import Testing
@testable import CodaCore

@Suite("Coda-02 portability")
@MainActor
struct PortedFeaturesTests {
    @Test func lxmcPlainJSONDecodesAndKeepsUnmatchedTracksLocal() throws {
        let json: [String: Any] = [
            "type": "playListPart_v2",
            "data": [
                "name": "Fixture",
                "list": [[
                    "id": "local:fixture",
                    "name": "Local Song",
                    "singer": "Local Artist",
                    "source": "local",
                    "interval": "03:21",
                    "meta": ["albumName": "Local Album"],
                ]],
            ],
        ]
        let data = try JSONSerialization.data(withJSONObject: json)
        let references = try LXMCPlaylistArchive.decode(data)
        #expect(references.count == 1)
        let track = try #require(references.first?.localFavoriteTrack)
        #expect(track.isLocalOnly)
        #expect(track.name == "Local Song")
        #expect(track.artistNames == "Local Artist")
        #expect(track.durationMS == 201_000)
    }

    @Test func localFavoritesKeepIdentityAndPersistAcrossInstances() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("favorites.json")
        let store = Coda02LocalFavoritesStore(storageURL: url)
        let track = Track(localID: "fixture", name: "Local Song",
                          artists: [ArtistRef(id: 0, name: "Local Artist")],
                          album: AlbumRef(id: 0, name: "Local Album", picUrl: nil),
                          durationMS: 1_000)
        try store.add(contentsOf: [track])
        #expect(store.contains(track))

        let reopened = Coda02LocalFavoritesStore(storageURL: url)
        #expect(reopened.tracks.map(\.identityKey) == [track.identityKey])
    }

    @Test func bilibiliSourceIsRecognized() {
        let reference = ExternalPluginTrackReference(
            pluginID: "mygo",
            kind: .myGo,
            remoteID: "bvid",
            sourceName: "哔哩哔哩",
            shareURL: nil,
            payload: nil
        )
        #expect(reference.isBilibili)
    }

}
