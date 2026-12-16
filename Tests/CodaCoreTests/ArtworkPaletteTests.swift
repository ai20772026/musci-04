import Testing
@testable import CodaCore

@Suite struct ArtworkPaletteTests {
    @Test func pageAccentUsesTheMostCommonColorBucket() {
        #expect(ArtworkPalette.dominantHex(in: [0xA53: 3, 0xF11: 7]) == "FF1111")
    }
}
