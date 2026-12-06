// NarrationCatalogTests.swift — narration mapping and that the audio files actually ship.

import XCTest
@testable import OneWordAtATime

@MainActor
final class NarrationCatalogTests: XCTestCase {

    func testCatalogShape() {
        XCTAssertTrue(NarrationCatalog.hasNarration("fables-the-fox-and-the-bell"))
        XCTAssertFalse(NarrationCatalog.hasNarration("mysteries-room-seven"))
        XCTAssertEqual(NarrationCatalog.voices(for: "fables-the-fox-and-the-bell"), [.female, .male])
        XCTAssertEqual(NarrationCatalog.voices(for: "microfiction-the-receipt"), [.female])
        XCTAssertEqual(NarrationCatalog.defaultVoice(for: "fables-the-fox-and-the-bell"), .female)
        XCTAssertEqual(NarrationCatalog.resourceBaseName(itemID: "abc", voice: .male), "abc-m")
        XCTAssertEqual(NarrationCatalog.resourceBaseName(itemID: "abc", voice: .female), "abc-f")
    }

    /// Audio is downloaded on demand, so every declared narration must have a well-formed remote URL.
    func testRemoteURLsResolve() {
        for (itemID, voices) in NarrationCatalog.voicesByItem {
            for voice in voices {
                let url = NarrationRemote.remoteURL(itemID: itemID, voice: voice)
                XCTAssertNotNil(url, "No remote URL for \(itemID)-\(voice.rawValue)")
                XCTAssertEqual(url?.scheme, "https")
                XCTAssertEqual(url?.lastPathComponent, "\(itemID)-\(voice.rawValue).mp3")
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
