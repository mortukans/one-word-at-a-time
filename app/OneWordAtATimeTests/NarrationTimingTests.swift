// NarrationTimingTests.swift — the generated per-token timings line up with the app's tokenizer.

import XCTest
@testable import OneWordAtATime

@MainActor
final class NarrationTimingTests: XCTestCase {

    func testTimingsAreBundledAndMatchTokenization() {
        let repo = CatalogRepository(bundle: Bundle.main)
        for (itemID, voices) in NarrationCatalog.voicesByItem {
            guard let item = repo.item(id: itemID) else {
                XCTFail("Narrated item not in catalog: \(itemID)")
                continue
            }
            guard let body = try? repo.body(for: item) else {
                XCTFail("No body for \(itemID)")
                continue
            }
            let tokenCount = Tokenizer.tokenize(body).count
            for voice in voices {
                guard let timing = NarrationTiming.load(itemID: itemID, voice: voice) else {
                    XCTFail("Missing timing: \(itemID)-\(voice.rawValue).align.json")
                    continue
                }
                XCTAssertEqual(timing.starts.count, tokenCount,
                               "\(itemID)-\(voice.rawValue): starts (\(timing.starts.count)) != tokens (\(tokenCount))")
                var previous: Double = -1
                for start in timing.starts {
                    XCTAssertGreaterThanOrEqual(start, previous, "\(itemID)-\(voice.rawValue): starts not monotonic")
                    previous = start
                }
            }
        }
    }

    func testIndexLookup() {
        let timing = NarrationTiming(item: "x", voice: "f", version: 1, tokenCount: 3, textHash: "", starts: [0, 1, 2])
        XCTAssertEqual(timing.index(at: -1), 0)
        XCTAssertEqual(timing.index(at: 0), 0)
        XCTAssertEqual(timing.index(at: 0.5), 0)
        XCTAssertEqual(timing.index(at: 1.0), 1)
        XCTAssertEqual(timing.index(at: 1.9), 1)
        XCTAssertEqual(timing.index(at: 99), 2)
    }
}
