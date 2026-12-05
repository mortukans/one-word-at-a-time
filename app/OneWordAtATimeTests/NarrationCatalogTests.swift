// NarrationCatalogTests.swift — narration mapping and that the audio files actually ship.

import XCTest
@testable import OneWordAtATime

@MainActor
final class NarrationCatalogTests: XCTestCase {

    func testCatalogShape() {
        XCTAssertTrue(NarrationCatalog.hasNarration("fables-the-fox-and-the-bell"))
        XCTAssertFalse(NarrationCatalog.hasNarration("short-stories-paper-lanterns"))
        XCTAssertEqual(NarrationCatalog.voices(for: "fables-the-fox-and-the-bell"), [.female, .male])
        XCTAssertEqual(NarrationCatalog.voices(for: "microfiction-the-receipt"), [.female])
        XCTAssertEqual(NarrationCatalog.defaultVoice(for: "short-stories-the-other-door"), .female)
        XCTAssertEqual(NarrationCatalog.resourceBaseName(itemID: "abc", voice: .male), "abc-m")
        XCTAssertEqual(NarrationCatalog.resourceBaseName(itemID: "abc", voice: .female), "abc-f")
    }

    /// Every declared narration must have its .mp3 bundled, in every declared voice.
    func testNarrationFilesAreBundled() {
        for (itemID, voices) in NarrationCatalog.voicesByItem {
            for voice in voices {
                let base = NarrationCatalog.resourceBaseName(itemID: itemID, voice: voice)
                XCTAssertNotNil(AudioNarrationPlayer.url(forBaseName: base), "Missing bundled audio: \(base).mp3")
            }
        }
    }

    /// Narration must only reference items that exist in the bundled catalog.
    func testNarratedItemsExistInCatalog() {
        let repo = CatalogRepository(bundle: Bundle.main)
        for itemID in NarrationCatalog.voicesByItem.keys {
            XCTAssertNotNil(repo.item(id: itemID), "Narration references unknown item: \(itemID)")
        }
    }
}
