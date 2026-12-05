// LocalizationTests.swift — the in-app language tables and lookup.

import XCTest
@testable import OneWordAtATime

@MainActor
final class LocalizationTests: XCTestCase {

    private func makeLocalization(_ language: AppLanguage) -> Localization {
        let defaults = UserDefaults(suiteName: "loc-test-\(UUID().uuidString)")!
        let prefs = Preferences(defaults: defaults)
        prefs.appLanguage = language
        return Localization(preferences: prefs)
    }

    /// Every Latvian key must have a Russian counterpart and vice versa: a missing translation on
    /// one side would otherwise silently fall back to English only in that language.
    func testTablesHaveMatchingKeys() {
        let lv = Set(Localization.lvStrings.keys)
        let ru = Set(Localization.ruStrings.keys)
        XCTAssertEqual(lv, ru, "lv-only: \(lv.subtracting(ru)) ; ru-only: \(ru.subtracting(lv))")
    }

    /// Format templates must keep the same %@/%d placeholders (same count) across languages.
    func testFormatTemplatePlaceholdersMatch() {
        func specifiers(_ s: String) -> Int {
            var count = 0
            var i = s.startIndex
            while let r = s.range(of: "%", range: i..<s.endIndex) {
                let next = s.index(after: r.lowerBound)
                if next < s.endIndex, s[next] == "@" || s[next] == "d" { count += 1 }
                i = next
            }
            return count
        }
        for (english, lv) in Localization.lvStrings where english.contains("%") {
            XCTAssertEqual(specifiers(english), specifiers(lv), "LV placeholders differ for: \(english)")
        }
        for (english, ru) in Localization.ruStrings where english.contains("%") {
            XCTAssertEqual(specifiers(english), specifiers(ru), "RU placeholders differ for: \(english)")
        }
    }

    func testLookupPerLanguage() {
        XCTAssertEqual(makeLocalization(.en)("Settings"), "Settings")
        XCTAssertEqual(makeLocalization(.lv)("Settings"), "Iestatījumi")
        XCTAssertEqual(makeLocalization(.ru)("Settings"), "Настройки")
    }

    func testUnknownKeyFallsBackToEnglish() {
        XCTAssertEqual(makeLocalization(.lv)("__does_not_exist__"), "__does_not_exist__")
        XCTAssertEqual(makeLocalization(.ru)("__does_not_exist__"), "__does_not_exist__")
    }

    func testFormatSubstitution() {
        let loc = makeLocalization(.en)
        XCTAssertEqual(loc.fmt("Genre: %@", "Poems"), "Genre: Poems")
    }

    func testLatvianPlural() {
        XCTAssertEqual(Localization.lvPlural(1, one: "vārds", other: "vārdi"), "vārds")
        XCTAssertEqual(Localization.lvPlural(21, one: "vārds", other: "vārdi"), "vārds")
        XCTAssertEqual(Localization.lvPlural(11, one: "vārds", other: "vārdi"), "vārdi")
        XCTAssertEqual(Localization.lvPlural(2, one: "vārds", other: "vārdi"), "vārdi")
        XCTAssertEqual(Localization.lvPlural(0, one: "vārds", other: "vārdi"), "vārdi")
    }

    func testRussianPlural() {
        XCTAssertEqual(Localization.ruPlural(1, one: "слово", few: "слова", many: "слов"), "слово")
        XCTAssertEqual(Localization.ruPlural(2, one: "слово", few: "слова", many: "слов"), "слова")
        XCTAssertEqual(Localization.ruPlural(5, one: "слово", few: "слова", many: "слов"), "слов")
        XCTAssertEqual(Localization.ruPlural(11, one: "слово", few: "слова", many: "слов"), "слов")
        XCTAssertEqual(Localization.ruPlural(21, one: "слово", few: "слова", many: "слов"), "слово")
        XCTAssertEqual(Localization.ruPlural(22, one: "слово", few: "слова", many: "слов"), "слова")
    }

    func testDeviceDefaultIsSupported() {
        XCTAssertTrue(AppLanguage.allCases.contains(AppLanguage.deviceDefault))
    }
}
