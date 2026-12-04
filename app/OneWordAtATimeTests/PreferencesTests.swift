import XCTest
@testable import OneWordAtATime

@MainActor
final class PreferencesTests: XCTestCase {
    /// A fresh, isolated defaults suite. Callers remove it with `removeSuite` in a `defer`.
    private func makeSuite() throws -> (defaults: UserDefaults, name: String) {
        let name: String = "preferences-tests-\(UUID().uuidString)"
        let defaults: UserDefaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        return (defaults: defaults, name: name)
    }

    private func removeSuite(_ suite: (defaults: UserDefaults, name: String)) {
        suite.defaults.removePersistentDomain(forName: suite.name)
    }

    func testDefaults() throws {
        let suite = try makeSuite()
        defer { removeSuite(suite) }

        let preferences = Preferences(defaults: suite.defaults)
        XCTAssertEqual(preferences.wpm, 250)
        XCTAssertEqual(preferences.groupSize, 1)
        XCTAssertEqual(preferences.fontSize, ReaderFontSize.medium)
        XCTAssertEqual(preferences.theme, ReaderTheme.system)
        XCTAssertTrue(preferences.punctuationPauses)
        XCTAssertTrue(preferences.keepScreenAwake)
        XCTAssertFalse(preferences.onboardingSeen)
        XCTAssertTrue(preferences.swipeLeftIsFaster)
        XCTAssertFalse(preferences.readerHintSeen)
    }

    func testClamping() throws {
        let suite = try makeSuite()
        defer { removeSuite(suite) }

        let preferences = Preferences(defaults: suite.defaults)
        preferences.wpm = 5_000
        XCTAssertEqual(preferences.wpm, 900)
        preferences.wpm = 10
        XCTAssertEqual(preferences.wpm, 100)
        preferences.wpm = 263
        XCTAssertEqual(preferences.wpm, 275)
        preferences.wpm = 262
        XCTAssertEqual(preferences.wpm, 250)

        preferences.groupSize = 9
        XCTAssertEqual(preferences.groupSize, 5)
        preferences.groupSize = 0
        XCTAssertEqual(preferences.groupSize, 1)
        preferences.groupSize = 3
        XCTAssertEqual(preferences.groupSize, 3)
    }

    func testClampedValueIsWhatGetsPersisted() throws {
        let suite = try makeSuite()
        defer { removeSuite(suite) }

        let preferences = Preferences(defaults: suite.defaults)
        preferences.wpm = 5_000
        preferences.groupSize = -4

        let reloaded = Preferences(defaults: suite.defaults)
        XCTAssertEqual(reloaded.wpm, 900)
        XCTAssertEqual(reloaded.groupSize, 1)
    }

    func testPersistenceAcrossInstances() throws {
        let suite = try makeSuite()
        defer { removeSuite(suite) }

        let preferences = Preferences(defaults: suite.defaults)
        preferences.wpm = 400
        preferences.groupSize = 3
        preferences.fontSize = ReaderFontSize.large
        preferences.theme = ReaderTheme.sepia
        preferences.punctuationPauses = false
        preferences.keepScreenAwake = false
        preferences.onboardingSeen = true
        preferences.swipeLeftIsFaster = false
        preferences.readerHintSeen = true

        let reloaded = Preferences(defaults: suite.defaults)
        XCTAssertEqual(reloaded.wpm, 400)
        XCTAssertEqual(reloaded.groupSize, 3)
        XCTAssertEqual(reloaded.fontSize, ReaderFontSize.large)
        XCTAssertEqual(reloaded.theme, ReaderTheme.sepia)
        XCTAssertFalse(reloaded.punctuationPauses)
        XCTAssertFalse(reloaded.keepScreenAwake)
        XCTAssertTrue(reloaded.onboardingSeen)
        XCTAssertFalse(reloaded.swipeLeftIsFaster)
        XCTAssertTrue(reloaded.readerHintSeen)
    }

    func testOutOfRangeStoredValuesAreClampedOnLoad() throws {
        let suite = try makeSuite()
        defer { removeSuite(suite) }

        suite.defaults.set(12_345, forKey: "pref.wpm")
        suite.defaults.set(42, forKey: "pref.groupSize")
        suite.defaults.set("gigantic", forKey: "pref.fontSize")
        suite.defaults.set("neon", forKey: "pref.theme")

        let preferences = Preferences(defaults: suite.defaults)
        XCTAssertEqual(preferences.wpm, 900)
        XCTAssertEqual(preferences.groupSize, 5)
        XCTAssertEqual(preferences.fontSize, ReaderFontSize.medium)
        XCTAssertEqual(preferences.theme, ReaderTheme.system)
    }

    func testResetReadingDefaultsKeepsOnboarding() throws {
        let suite = try makeSuite()
        defer { removeSuite(suite) }

        let preferences = Preferences(defaults: suite.defaults)
        preferences.wpm = 600
        preferences.groupSize = 4
        preferences.fontSize = ReaderFontSize.small
        preferences.theme = ReaderTheme.dark
        preferences.punctuationPauses = false
        preferences.keepScreenAwake = false
        preferences.swipeLeftIsFaster = false
        preferences.onboardingSeen = true
        preferences.readerHintSeen = true

        preferences.resetReadingDefaults()

        XCTAssertEqual(preferences.wpm, 250)
        XCTAssertEqual(preferences.groupSize, 1)
        XCTAssertEqual(preferences.fontSize, ReaderFontSize.medium)
        XCTAssertEqual(preferences.theme, ReaderTheme.system)
        XCTAssertTrue(preferences.punctuationPauses)
        XCTAssertTrue(preferences.keepScreenAwake)
        XCTAssertTrue(preferences.swipeLeftIsFaster)
        XCTAssertTrue(preferences.onboardingSeen)
        XCTAssertTrue(preferences.readerHintSeen)

        let reloaded = Preferences(defaults: suite.defaults)
        XCTAssertEqual(reloaded.wpm, 250)
        XCTAssertEqual(reloaded.theme, ReaderTheme.system)
        XCTAssertTrue(reloaded.onboardingSeen)
    }

    func testResetAll() throws {
        let suite = try makeSuite()
        defer { removeSuite(suite) }

        let preferences = Preferences(defaults: suite.defaults)
        preferences.wpm = 600
        preferences.theme = ReaderTheme.dark
        preferences.onboardingSeen = true
        preferences.readerHintSeen = true

        preferences.resetAll()

        XCTAssertEqual(preferences.wpm, 250)
        XCTAssertEqual(preferences.theme, ReaderTheme.system)
        XCTAssertFalse(preferences.onboardingSeen)
        XCTAssertFalse(preferences.readerHintSeen)

        let reloaded = Preferences(defaults: suite.defaults)
        XCTAssertEqual(reloaded.wpm, 250)
        XCTAssertFalse(reloaded.onboardingSeen)
        XCTAssertFalse(reloaded.readerHintSeen)
    }
}
