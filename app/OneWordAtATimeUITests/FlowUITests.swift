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

    /// Tap at the element's on-screen centre, not via `element.tap()`. The reader's word area is a
    /// full-screen accessibility button (VoiceOver tap-to-pause) that overlaps every control, which
    /// makes XCUITest's own hit-resolution for `element.tap()` pick the wrong target; a coordinate
    /// tap routes through the real SwiftUI hit test exactly as a finger does.
    private func tap(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let e: XCUIElement = waitFor(id, file: file, line: line)
        let frame: CGRect = e.frame
        if frame.width > 0, frame.height > 0 {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
                .withOffset(CGVector(dx: frame.midX, dy: frame.midY))
                .tap()
        } else if e.isHittable {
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

    /// Types into a field and puts the keyboard away. The keyboard of a fresh simulator slides in
    /// late and moves the form, so wait for it instead of tapping where a control used to be.
    private func enter(_ text: String, into id: String) {
        sleep(1)
        tap(id)
        sleep(1)
        app.typeText(text)
        sleep(1)
        if element("editor.done").exists { tap("editor.done") }
        sleep(1)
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

        // Leaving the app while it plays pauses and keeps the place; nothing plays on by itself.
        tap("reader.playPause")
        sleep(2)
        XCUIDevice.shared.press(.home)
        sleep(4)
        app.activate()
        waitFor("reader.playPause")
        sleep(1)
        XCTAssertEqual(element("reader.playPause").label, "Play")
        let returned: String = waitFor("reader.status").label
        sleep(2)
        XCTAssertEqual(element("reader.status").label, returned, "Reading went on after coming back")

        tap("reader.done")
        XCTAssertFalse(element("reader.done").waitForExistence(timeout: 2), "Done did not close the reader")
        waitFor("discover.continue")
        shot("09-discover-continue-card")
        tap("discover.continue")
        waitFor("reader.playPause")
        let resumed: String = waitFor("reader.status").label
        XCTAssertEqual(resumed, returned, "Resume position differs from where reading stopped")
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
    func testCompleteAShortPiece() {
        launch(skipOnboarding: true)
        scrollTo("genre.microfiction")
        tap("genre.microfiction")
        waitFor("row.microfiction-the-receipt")
        shot("16-category-microfiction")
        tap("row.microfiction-the-receipt")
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
        XCTAssertEqual(element("detail.start").label, "Read again")

        // Opening a finished piece and leaving without playing keeps it finished.
        tap("detail.start")
        waitFor("reader.playPause")
        tap("reader.done")
        XCTAssertFalse(element("reader.done").waitForExistence(timeout: 2), "Done did not close the reader")
        XCTAssertEqual(waitFor("detail.start").label, "Read again", "Looking into a finished piece lost its Read mark")
    }

    /// J6: finish a short piece, then take the "What was it about?" quiz end to end.
    func testQuizFlowAfterCompletion() {
        launch(skipOnboarding: true)
        scrollTo("genre.microfiction")
        tap("genre.microfiction")
        waitFor("row.microfiction-the-receipt")
        tap("row.microfiction-the-receipt")
        waitFor("detail.start")
        tap("detail.start")
        waitFor("reader.playPause")
        if element("reader.hintDismiss").exists { tap("reader.hintDismiss") }
        for _ in 0..<26 { tap("reader.wpmUp") }
        for _ in 0..<4 { tap("reader.wordsUp") }
        tap("reader.playPause")
        waitFor("completion.title", timeout: 40)
        sleep(1)

        tap("completion.quiz")
        waitFor("quiz.title")
        shot("29-quiz-choose-length")
        tap("quiz.begin")

        // The Receipt has one set of three questions.
        for i in 0..<3 {
            waitFor("quiz.answer.0")
            tap("quiz.answer.0")
            waitFor("quiz.next")
            shot("30-quiz-question-\(i + 1)")
            tap("quiz.next")
        }

        waitFor("quiz.result")
        shot("31-quiz-result")
        tap("quiz.backToLibrary")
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
        enter("My article", into: "editor.title")
        enter("The tide comes in slowly. One word, then another, and the shore keeps its patience. Read me again tomorrow.", into: "editor.body")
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
