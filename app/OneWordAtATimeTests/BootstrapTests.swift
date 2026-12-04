import XCTest
@testable import OneWordAtATime

final class BootstrapTests: XCTestCase {
    func testLottieResourcesAreBundled() {
        let names = ["splash_drop", "wave_loop", "play_pause", "ripple_tap", "swipe_hint", "bookmark_splash", "paper_boat", "tide_complete"]
        for name in names {
            XCTAssertNotNil(Bundle.main.url(forResource: name, withExtension: "json"), "\(name).json missing from bundle")
        }
    }
}
