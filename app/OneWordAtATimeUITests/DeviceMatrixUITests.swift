// DeviceMatrixUITests.swift — one walk through every main screen for a given phone size, text size
// and language, checking that nothing important falls off the screen.
//
// Runs only when MATRIX=1 (.github/mac-tests.sh sets it per simulator). MATRIX_LANGUAGE=lv starts
// the app on a Latvian phone.

import XCTest

final class DeviceMatrixUITests: XCTestCase {
    private var app: XCUIApplication!

    private var isLatvian: Bool {
        return ProcessInfo.processInfo.environment["MATRIX_LANGUAGE"] == "lv"
    }

    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["MATRIX"] == "1", "Runs only from mac-tests.sh")
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-skipOnboarding"]
        if isLatvian { app.launchArguments += ["-AppleLanguages", "(lv)"] }
        app.launch()
    }

    // MARK: helpers

    private func element(_ id: String) -> XCUIElement {
        return app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func tap(_ id: String, timeout: TimeInterval = 15) {
        let e = element(id)
        guard e.waitForExistence(timeout: timeout) else { return XCTFail("Missing element: \(id)") }
        let frame = e.frame
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: frame.midX, dy: frame.midY))
            .tap()
    }

    private func assertOnScreen(_ id: String, line: UInt = #line) {
        let e = element(id)
        guard e.waitForExistence(timeout: 5) else { return XCTFail("Missing element: \(id)", line: line) }
        let screen = app.frame.insetBy(dx: -1, dy: -1)
        XCTAssertTrue(screen.contains(e.frame), "\(id) is off the screen: \(e.frame) in \(app.frame)", line: line)
    }

    private func scrollTo(_ id: String) {
        // Clear of the floating tab bar, or the tap would land on it.
        let limit = app.frame.maxY - 120
        for _ in 0..<25 {
            let e = element(id)
            if e.exists, e.frame.height > 0, e.frame.midY > 100, e.frame.midY < limit { return }
            app.swipeUp(velocity: .slow)
        }
    }

    private func shot(_ name: String) {
        guard let dir = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"], !dir.isEmpty else { return }
        let url = URL(fileURLWithPath: dir, isDirectory: true)
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: url.appendingPathComponent(name + ".png"))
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

    // MARK: walks

    func testReadFinishAndQuiz() {
        shot("01-discover")
        let genre = isLatvian ? "genre.lv-dainas" : "genre.microfiction"
        let row = isLatvian ? "row.lv-dainas-dziedot-dzimu" : "row.microfiction-the-receipt"
        scrollTo(genre)
        shot("02-genres")
        tap(genre)
        scrollTo(row)
        tap(row)
        sleep(1)
        shot("03-detail")
        scrollTo("detail.start")
        tap("detail.start")
        for id in ["reader.done", "reader.adjust", "reader.playPause", "reader.wpmUp", "reader.wordsUp", "reader.restart", "reader.status"] {
            assertOnScreen(id)
        }
        shot("04-reader-hint")
        if element("reader.hintDismiss").exists { tap("reader.hintDismiss") }
        for _ in 0..<4 { tap("reader.wordsUp") }
        sleep(1)
        shot("05-reader-five-words")
        tap("reader.playPause")
        XCTAssertTrue(element("completion.title").waitForExistence(timeout: 90))
        sleep(3)
        shot("06-completion")
        for id in ["completion.title", "completion.quiz", "completion.again", "completion.back"] {
            assertOnScreen(id)
        }
        tap("completion.quiz")
        sleep(1)
        shot("07-quiz-length")
        assertOnScreen("quiz.begin")
        tap("quiz.begin")
        sleep(1)
        shot("08-quiz-question")
        for _ in 0..<3 {
            scrollTo("quiz.answer.0")
            tap("quiz.answer.0")
            sleep(1)
            assertOnScreen("quiz.next")
            shot("09-quiz-answered")
            tap("quiz.next")
            sleep(1)
        }
        shot("10-quiz-result")
        assertOnScreen("quiz.backToLibrary")
    }

    func testLibraryEditorAndSettings() {
        app.buttons[isLatvian ? "Mana bibliotēka" : "My Library"].firstMatch.tap()
        sleep(1)
        shot("20-library")
        tap("library.add")
        sleep(1)
        shot("24-editor")
        tap("editor.back")
        sleep(1)
        app.buttons[isLatvian ? "Iestatījumi" : "Settings"].firstMatch.tap()
        sleep(1)
        shot("21-settings")
        app.swipeUp()
        shot("22-settings-2")
        app.swipeUp()
        shot("23-settings-3")
        scrollTo("settings.howItWorks")
        tap("settings.howItWorks")
        sleep(1)
        app.swipeUp()
        shot("25-how-it-works")
        app.swipeUp()
        shot("26-how-it-works-2")
    }

    /// The words of a pasted text that an ordinary one-word reader gets wrong.
    func testOddTexts() {
        let samples: [(name: String, text: String)] = [
            ("arabic", "مرحبا بالعالم"),
            ("hebrew", "שלום עולם"),
            ("chinese", "今天天气很好，我们一起去公园散步吧。"),
            ("long-word", "Donaudampfschifffahrtsgesellschaft and more"),
            ("latvian-word", "pretpulksteņrādītājvirziens un vēl"),
            ("url", "https://example.com/articles/2026/12/a-very-long-address-that-never-ends?page=2 end")
        ]
        for sample in samples {
            app.buttons[isLatvian ? "Mana bibliotēka" : "My Library"].firstMatch.tap()
            sleep(1)
            tap("library.add")
            enter(sample.text, into: "editor.body")
            tap("editor.saveRead")
            XCTAssertTrue(element("reader.playPause").waitForExistence(timeout: 10))
            if element("reader.hintDismiss").exists { tap("reader.hintDismiss") }
            sleep(1)
            shot("30-" + sample.name)
            tap("reader.done")
            sleep(1)
        }
        shot("31-library-rows")
        tap("library.add")
        enter("Pa vienam", into: "editor.body")
        shot("32-editor-counter")
    }
}
