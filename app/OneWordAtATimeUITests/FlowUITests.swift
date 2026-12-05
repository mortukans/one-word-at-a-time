// FlowUITests.swift — end-to-end journeys (REQUIREMENTS §10) on the simulator.
// Every step saves a screenshot to $SCREENSHOT_DIR (passed by CI as TEST_RUNNER_SCREENSHOT_DIR)
// so the real UI can be reviewed from the CI artifacts.

import XCTest

final class FlowUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    // MARK: helpers

    private func launch(skipOnboarding: Bool, extra: [String] = []) {
        var args: [String] = ["-uiTesting"]
        if skipOnboarding { args.append("-skipOnboarding") }
        args.append(contentsOf: extra)
        app.launchArguments = args
        app.launch()
    }

    private func element(_ id: String) -> XCUIElement {
        return app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    @discardableResult
    private func waitFor(_ id: String, timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let e: XCUIElement = element(id)
        XCTAssertTrue(e.waitForExistence(timeout: timeout), "Missing element: \(id)", file: file, line: line)
        return e
    }

    private func tap(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let e: XCUIElement = waitFor(id, file: file, line: line)
        if e.isHittable {
            e.tap()
        } else {
            e.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        }
    }

    private func shot(_ name: String) {
        let screenshot: XCUIScreenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        if let dir: String = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"], !dir.isEmpty {
            let url = URL(fileURLWithPath: dir, isDirectory: true)
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            try? screenshot.pngRepresentation.write(to: url.appendingPathComponent(name + ".png"))
        }
    }

    private func scrollTo(_ id: String, maxSwipes: Int = 12) {
        let e: XCUIElement = element(id)
        var swipes: Int = 0
        while !(e.exists && e.isHittable) && swipes < maxSwipes {
            app.swipeUp()
            swipes += 1
        }
    }

    // MARK: journeys

    /// J1: first launch → welcome → Discover → detail → reader plays, pauses, saves, resumes.
    func testFirstLaunchReadAndResume() {
        launch(skipOnboarding: false)
        waitFor("welcome.start")
        shot("01-welcome")
        tap("welcome.how")
        sleep(1)
        shot("02-how-it-works")
        if element("how.close").exists { tap("how.close") }
        tap("welcome.start")

        waitFor("discover.hero.read")
        shot("03-discover-top")
        app.swipeUp()
        shot("04-discover-genres")
        app.swipeUp()
        shot("05-discover-all-reads")
        app.swipeDown(); app.swipeDown()

        tap("discover.hero.read")
        waitFor("reader.playPause")
        shot("06-reader-paused")
        if element("reader.hintDismiss").exists { tap("reader.hintDismiss") }
        let before: String = element("reader.status").label
        tap("reader.playPause")
        sleep(5)
        shot("07-reader-playing")
        // Tap the word to pause; controls come back.
        element("reader.word").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        waitFor("reader.playPause")
        let after: String = waitFor("reader.status").label
        XCTAssertNotEqual(before, after, "Reader did not advance while playing")
        shot("08-reader-paused-midway")

        let doneElement: XCUIElement = element("reader.done")
        let doneCount: Int = app.descendants(matching: .any).matching(identifier: "reader.done").count
        let wordFrame: CGRect = element("reader.word").frame
        print("DIAG done frame=\(doneElement.frame) hittable=\(doneElement.isHittable) count=\(doneCount)")
        print("DIAG word frame=\(wordFrame)")
        print("DIAG TREE BEGIN")
        print(app.debugDescription)
        print("DIAG TREE END")
        tap("reader.done")
        sleep(2)
        shot("08b-after-done")
        XCTAssertFalse(element("reader.done").exists, "Done did not close the reader")
        waitFor("discover.continue")
        shot("09-discover-continue-card")
        tap("discover.continue")
        waitFor("reader.playPause")
        let resumed: String = waitFor("reader.status").label
        XCTAssertEqual(resumed, after, "Resume position differs from where reading stopped")
        tap("reader.done")
    }

    /// J2: explicit controls change speed and words; the sheet opens; values persist in the reader.
    func testReaderControlsAndSheet() {
        launch(skipOnboarding: true)
        tap("discover.hero.read")
        waitFor("reader.playPause")
        if element("reader.hintDismiss").exists { tap("reader.hintDismiss") }

        XCTAssertEqual(waitFor("reader.wpmValue").label, "250 words per minute")
        tap("reader.wpmUp")
        XCTAssertEqual(element("reader.wpmValue").label, "275 words per minute")
        tap("reader.wordsUp"); tap("reader.wordsUp")
        XCTAssertEqual(element("reader.wordsValue").label, "3 words on screen")
        shot("10-reader-3-words")

        // Swipe gestures: left = faster, up = more words.
        let word: XCUIElement = element("reader.word")
        let start = word.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.45))
        start.press(forDuration: 0.05, thenDragTo: word.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.45)))
        sleep(2)
        XCTAssertNotEqual(waitFor("reader.wpmValue").label, "275 words per minute", "Horizontal swipe did not change speed")
        shot("11-reader-after-swipe")

        tap("reader.adjust")
        waitFor("sheet.title")
        sleep(1)
        shot("12-make-it-yours")
        tap("sheet.theme.dark")
        sleep(1)
        shot("13-make-it-yours-dark")
        tap("sheet.theme.sepia")
        sleep(1)
        shot("14-make-it-yours-sepia")
        // Expand the sheet so Reset is on screen, then reset and close.
        element("sheet.title").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)))
        sleep(1)
        scrollTo("sheet.reset", maxSwipes: 4)
        shot("14b-make-it-yours-expanded")
        tap("sheet.reset")
        tap("sheet.close")
        XCTAssertEqual(waitFor("reader.wpmValue").label, "250 words per minute")
        shot("15-reader-sepia")
        tap("reader.done")
    }

    /// J5: finish a very short piece and see the completion screen.
    func testCompleteAHaiku() {
        launch(skipOnboarding: true)
        scrollTo("genre.haikus")
        tap("genre.haikus")
        waitFor("row.haikus-first-snow")
        shot("16-category-haikus")
        tap("row.haikus-first-snow")
        waitFor("detail.start")
        shot("17-detail")
        tap("detail.start")
        waitFor("reader.playPause")
        if element("reader.hintDismiss").exists { tap("reader.hintDismiss") }
        // Fastest settings so ~40 words finish quickly.
        for _ in 0..<26 { tap("reader.wpmUp") }
        for _ in 0..<4 { tap("reader.wordsUp") }
        tap("reader.playPause")
        waitFor("completion.title", timeout: 40)
        sleep(3)
        shot("18-completion")
        tap("completion.back")
        waitFor("detail.start")
        shot("19-detail-completed")
    }

    /// J3: add a custom text, read it, find it in the library, delete nothing (data-loss check is in unit tests).
    func testAddCustomTextAndLibrary() {
        launch(skipOnboarding: true)
        app.buttons["My Library"].firstMatch.tap()
        sleep(1)
        shot("20-library-empty")
        if element("library.empty.add").exists { tap("library.empty.add") } else { tap("library.add") }
        waitFor("editor.title")
        shot("21-editor-empty")
        tap("editor.title")
        app.typeText("My article")
        tap("editor.body")
        app.typeText("The tide comes in slowly. One word, then another, and the shore keeps its patience. Read me again tomorrow.")
        shot("22-editor-filled")
        tap("editor.saveRead")
        // A "Saved." notice may appear first.
        if app.alerts.firstMatch.waitForExistence(timeout: 3) { app.alerts.firstMatch.buttons.firstMatch.tap() }
        waitFor("reader.playPause")
        shot("23-reader-custom-text")
        tap("reader.done")
        sleep(1)
        shot("24-library-with-text")
        XCTAssertTrue(app.staticTexts["My article"].waitForExistence(timeout: 5), "Saved text is not listed in the library")
    }

    /// Settings renders and its controls exist.
    func testSettings() {
        launch(skipOnboarding: true)
        app.buttons["Settings"].firstMatch.tap()
        waitFor("settings.wpm")
        shot("25-settings-top")
        app.swipeUp()
        shot("26-settings-middle")
        app.swipeUp()
        shot("27-settings-bottom")
        app.swipeDown(); app.swipeDown()
        scrollTo("settings.howItWorks")
        tap("settings.howItWorks")
        sleep(1)
        shot("28-how-it-works-pushed")
    }
}

/// Temporary diagnostics for "Done resumes playback instead of closing".
final class DoneDiagnosticsUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-skipOnboarding"]
        app.launch()
    }

    private func el(_ id: String) -> XCUIElement {
        return app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func openReader() {
        XCTAssertTrue(el("discover.hero.read").waitForExistence(timeout: 10))
        el("discover.hero.read").tap()
        XCTAssertTrue(el("reader.playPause").waitForExistence(timeout: 10))
        if el("reader.hintDismiss").exists { el("reader.hintDismiss").tap() }
    }

    private func report(_ name: String) {
        sleep(2)
        let open: Bool = el("reader.done").exists
        let value: String = open ? String(describing: el("reader.word").value ?? "") : "-"
        print("DIAGRESULT \(name): readerOpen=\(open) state=\(value)")
    }

    func testA_buttonPlayButtonPauseThenDone() {
        openReader()
        el("reader.playPause").tap(); sleep(3)
        el("reader.playPause").tap(); sleep(1)
        el("reader.done").tap()
        report("A play(button) pause(button) Done")
    }

    func testB_buttonPlayWordPauseThenDone() {
        openReader()
        el("reader.playPause").tap(); sleep(5)
        el("reader.word").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap(); sleep(2)
        el("reader.done").tap()
        report("B play(button) pause(word tap) Done")
    }

    func testC_doneWhilePlayingControlsVisible() {
        openReader()
        el("reader.playPause").tap(); sleep(1)
        el("reader.done").tap()
        report("C Done while playing")
    }

    func testD_wordPauseThenAdjust() {
        openReader()
        el("reader.playPause").tap(); sleep(5)
        el("reader.word").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap(); sleep(2)
        el("reader.adjust").tap(); sleep(2)
        print("DIAGRESULT D adjust after word-pause: sheetOpen=\(el("sheet.title").exists) state=\(String(describing: el("reader.word").value ?? ""))")
    }

    func testE_noPlayDone() {
        openReader()
        el("reader.done").tap()
        report("E Done without playing")
    }
}

final class DoneDiagnostics2UITests: XCTestCase {
    private func el(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        return app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func readPauseDone(_ app: XCUIApplication, _ name: String) {
        XCTAssertTrue(el(app, "discover.hero.read").waitForExistence(timeout: 10))
        el(app, "discover.hero.read").tap()
        XCTAssertTrue(el(app, "reader.playPause").waitForExistence(timeout: 10))
        if el(app, "reader.hintDismiss").exists { el(app, "reader.hintDismiss").tap() }
        el(app, "reader.playPause").tap(); sleep(4)
        el(app, "reader.word").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap(); sleep(2)
        let before: String = String(describing: el(app, "reader.word").value ?? "")
        el(app, "reader.done").tap(); sleep(2)
        let open: Bool = el(app, "reader.done").exists
        let after: String = open ? String(describing: el(app, "reader.word").value ?? "") : "-"
        print("DIAGRESULT \(name): beforeDone=\(before) readerOpen=\(open) after=\(after) keyboards=\(app.keyboards.count) readerDoneCount=\(app.descendants(matching: .any).matching(identifier: "reader.done").count)")
    }

    func testF_skipOnboardingWithSwipes() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-skipOnboarding"]
        app.launch()
        XCTAssertTrue(el(app, "discover.hero.read").waitForExistence(timeout: 10))
        app.swipeUp(); app.swipeUp(); app.swipeDown(); app.swipeDown()
        readPauseDone(app, "F skipOnboarding + swipes")
    }

    func testG_welcomeNoSwipes() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()
        XCTAssertTrue(el(app, "welcome.start").waitForExistence(timeout: 10))
        el(app, "welcome.start").tap()
        readPauseDone(app, "G welcome, no how-it-works, no swipes")
    }

    func testH_welcomeHowItWorksNoSwipes() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()
        XCTAssertTrue(el(app, "welcome.how").waitForExistence(timeout: 10))
        el(app, "welcome.how").tap(); sleep(1)
        if el(app, "how.close").exists { el(app, "how.close").tap() }
        sleep(1)
        el(app, "welcome.start").tap()
        readPauseDone(app, "H welcome + how-it-works, no swipes")
    }
}

final class DoneDiagnostics3UITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-skipOnboarding"]
        app.launch()
        XCTAssertTrue(el("discover.hero.read").waitForExistence(timeout: 10))
        el("discover.hero.read").tap()
        XCTAssertTrue(el("reader.playPause").waitForExistence(timeout: 10))
        if el("reader.hintDismiss").exists { el("reader.hintDismiss").tap() }
        el("reader.playPause").tap(); sleep(5)
        el("reader.word").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }

    private func el(_ id: String) -> XCUIElement {
        return app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func result(_ name: String) {
        sleep(2)
        let open: Bool = el("reader.done").exists
        let value: String = open ? String(describing: el("reader.word").value ?? "") : "-"
        print("DIAGRESULT \(name): readerOpen=\(open) state=\(value)")
    }

    func testI_longWaitNoQuery() {
        sleep(7)
        el("reader.done").tap()
        result("I pause, wait 7s, Done (no query)")
    }

    func testJ_immediateQuery() {
        let v: String = String(describing: el("reader.word").value ?? "")
        el("reader.done").tap()
        result("J pause, query value (\(v)) immediately, Done")
    }

    func testK_rawCoordinate() {
        sleep(4)
        let f: CGRect = el("reader.done").frame
        app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0)).withOffset(CGVector(dx: f.midX, dy: f.midY)).tap()
        result("K pause, wait 4s, raw coordinate tap at Done centre \(f.midX),\(f.midY)")
    }

    func testL_secondTapAndOtherButtons() {
        sleep(4)
        el("reader.skipBack").tap(); sleep(1)
        let afterSkip: String = el("reader.status").label
        el("reader.wpmUp").tap(); sleep(1)
        let afterWpm: String = el("reader.wpmValue").label
        el("reader.done").tap(); sleep(2)
        let open1: Bool = el("reader.done").exists
        var open2: Bool = open1
        if open1 { el("reader.done").tap(); sleep(2); open2 = el("reader.done").exists }
        print("DIAGRESULT L pause, wait 4s: skipBack->\(afterSkip) wpmUp->\(afterWpm) doneOpenAfter1=\(open1) doneOpenAfter2=\(open2)")
    }
}
