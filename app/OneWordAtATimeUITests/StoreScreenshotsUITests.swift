// StoreScreenshotsUITests.swift — real App Store captures (01.png … 09.png).
//
// Runs only when STORE_SHOTS=1 (the "Store screenshots" workflow sets TEST_RUNNER_STORE_SHOTS),
// on a 6.9" iPhone so the captures are 1320 × 2868. Each test launches fresh and saves one
// numbered PNG to $SCREENSHOT_DIR; tools/build_store.py then places them in the store frames.

import XCTest

final class StoreScreenshotsUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["STORE_SHOTS"] == "1",
                          "Store screenshots run only from the screenshots workflow")
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-skipOnboarding"]
        app.launch()
    }

    // MARK: helpers

    private func element(_ id: String) -> XCUIElement {
        return app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    @discardableResult
    private func waitFor(_ id: String, timeout: TimeInterval = 15) -> XCUIElement {
        let e = element(id)
        XCTAssertTrue(e.waitForExistence(timeout: timeout), "Missing element: \(id)")
        return e
    }

    private func tap(_ id: String, timeout: TimeInterval = 15) {
        let e = waitFor(id, timeout: timeout)
        let frame = e.frame
        if frame.width > 0, frame.height > 0 {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
                .withOffset(CGVector(dx: frame.midX, dy: frame.midY))
                .tap()
        } else {
            e.tap()
        }
    }

    private func scrollTo(_ id: String, maxSwipes: Int = 12) {
        let e = element(id)
        var swipes = 0
        while !(e.exists && e.isHittable) && swipes < maxSwipes {
            app.swipeUp()
            swipes += 1
        }
    }

    private func save(_ number: Int) {
        let screenshot = XCUIScreen.main.screenshot()
        let name = String(format: "%02d", number)
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        if let dir = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"], !dir.isEmpty {
            let url = URL(fileURLWithPath: dir, isDirectory: true)
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            try? screenshot.pngRepresentation.write(to: url.appendingPathComponent(name + ".png"))
        }
    }

    private func dismissHint() {
        if element("reader.hintDismiss").exists { tap("reader.hintDismiss") }
    }

    private func openItem(genre: String, item: String) {
        scrollTo("genre.\(genre)")
        tap("genre.\(genre)")
        tap("row.\(item)")
        waitFor("detail.start")
    }

    /// Opens The Receipt and reads it to the end at top speed.
    private func finishTheReceipt() {
        openItem(genre: "microfiction", item: "microfiction-the-receipt")
        tap("detail.start")
        waitFor("reader.playPause")
        dismissHint()
        for _ in 0..<26 { tap("reader.wpmUp") }
        for _ in 0..<4 { tap("reader.wordsUp") }
        tap("reader.playPause")
        waitFor("completion.title", timeout: 60)
        sleep(3)
    }

    // MARK: shots (one per test, in store order)

    /// 01 — the reader, mid-text, controls hidden.
    func test01ReaderPlaying() {
        tap("discover.hero.read")
        waitFor("reader.playPause")
        dismissHint()
        tap("reader.playPause")
        sleep(6)
        save(1)
    }

    /// 02 — listen & read: the narration playing with the synced word.
    func test02ListenAndRead() {
        openItem(genre: "fables", item: "fables-the-fox-and-the-bell")
        tap("detail.listen")
        tap("listenRead.playPause", timeout: 90)
        sleep(7)
        save(2)
    }

    /// 03 — the quiz: first question, before answering.
    func test03Quiz() {
        finishTheReceipt()
        tap("completion.quiz")
        tap("quiz.begin")
        waitFor("quiz.answer.3")
        sleep(2)
        save(3)
    }

    /// 04 — a genre shelf.
    func test04Category() {
        scrollTo("genre.mysteries")
        tap("genre.mysteries")
        waitFor("row.mysteries-room-seven")
        sleep(2)
        save(4)
    }

    /// 05 — three words on screen while playing.
    func test05WordGroups() {
        tap("discover.hero.read")
        waitFor("reader.playPause")
        dismissHint()
        tap("reader.wordsUp")
        tap("reader.wordsUp")
        tap("reader.playPause")
        sleep(6)
        save(5)
    }

    /// 06 — Adjust reading: speed and words.
    func test06Pace() {
        tap("discover.hero.read")
        waitFor("reader.playPause")
        dismissHint()
        tap("reader.adjust")
        waitFor("sheet.title")
        sleep(2)
        save(6)
    }

    /// 07 — adding your own text.
    func test07AddText() {
        app.buttons["My Library"].firstMatch.tap()
        sleep(1)
        if element("library.empty.add").exists { tap("library.empty.add") } else { tap("library.add") }
        tap("editor.title")
        app.typeText("A letter worth reading slowly")
        tap("editor.body")
        app.typeText("Attention is the rarest thing we give each other, and the first thing we spend without noticing. A page asks for all of it at once. A single word asks for almost nothing: only that you meet it, and then the next one.")
        sleep(1)
        save(7)
    }

    /// 08 — the dark theme in the reader.
    func test08DarkTheme() {
        tap("discover.hero.read")
        waitFor("reader.playPause")
        dismissHint()
        tap("reader.adjust")
        tap("sheet.theme.dark")
        sleep(1)
        tap("sheet.close")
        tap("reader.playPause")
        sleep(6)
        save(8)
    }

    /// 09 — the completion screen (with the quiz entry).
    func test09Completion() {
        finishTheReceipt()
        save(9)
    }
}
