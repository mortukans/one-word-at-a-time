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

    func testComposedPhrasesInLatvian() throws {
        let loc = makeLocalization(.lv)
        XCTAssertEqual(loc.wordsLabel(1_201), "1\u{00A0}201 vārds")
        XCTAssertEqual(loc.percentRead(21), "izlasīts 21 procents")
        XCTAssertEqual(loc.percentRead(42), "izlasīti 42 procenti")
        XCTAssertEqual(loc.statusSpoken(completed: 42, total: 310, progress: 42.0 / 310.0), "42 no 310 vārdiem, 14 procenti")
        XCTAssertEqual(loc.readIn(seconds: 200), "Izlasīts 3 min 20 s laikā")
        XCTAssertNil(loc.readIn(seconds: 5))
        XCTAssertEqual(loc.fmt("%@ left", loc.readingTimeLabel(wordCount: 10, wpm: 250)), "vēl mazāk par 1 min")
        XCTAssertEqual(loc.editorHelper(.bodyOver(1_500)), "Tekstā ir 1\u{00A0}500 rakstzīmes par daudz. Saīsini to, lai saglabātu.")
        XCTAssertEqual(loc.editorHelper(.titleOver(1)), "Nosaukumā ir 1 rakstzīme par daudz. Drīkst būt līdz 100.")
        XCTAssertEqual(loc.editorHelper(.nearLimit), "Drīz būs sasniegts 20 000 rakstzīmju ierobežojums.")
        let notices: [TextEditorNotice] = [TextImportError.unreadable, .notUTF8, .binary, .empty].map { TextEditorNotice.importFailure($0) }
            + [TextEditorNotice.emptyClipboard, TextEditorNotice.saveFailed, TextEditorNotice.progressReset(after: .stay)]
        for notice in notices {
            XCTAssertNotEqual(loc(notice.title), notice.title)
            XCTAssertNotEqual(loc(notice.message), notice.message)
        }
    }

    func testComposedPhrasesInEnglishAreUnchanged() {
        let loc = makeLocalization(.en)
        XCTAssertEqual(loc.wordsLabel(1_204), "1,204 words")
        XCTAssertEqual(loc.wordsLabel(1), "1 word")
        XCTAssertEqual(loc.percentRead(42), "42 percent read")
        XCTAssertEqual(loc.readIn(seconds: 200), "Read in 3 min 20 s")
        XCTAssertEqual(loc.fmt("%@ left", loc.readingTimeLabel(wordCount: 500, wpm: 250)), "2 min left")
        XCTAssertEqual(loc.editorHelper(.bodyOver(1)), "Too long by 1 character. Shorten it to save.")
    }

    func testLastOpenedInLatvian() throws {
        var calendar: Calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Riga"))
        func day(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
            return try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)))
        }
        let now: Date = try day(2026, 12, 25) // a Friday
        func label(_ date: Date?) -> String {
            return LibraryFormat.lastOpenedLabel(date, now: now, calendar: calendar, language: .lv)
        }
        XCTAssertEqual(label(nil), "vēl nav atvērts")
        XCTAssertEqual(label(now), "atvērts šodien")
        XCTAssertEqual(label(try day(2026, 12, 24)), "atvērts vakar")
        XCTAssertEqual(label(try day(2026, 12, 22)), "atvērts otrdien")
        XCTAssertEqual(label(try day(2026, 12, 20)), "atvērts svētdien")
        let november: String = label(try day(2026, 11, 28))
        XCTAssertTrue(november.hasPrefix("atvērts 28. nov"), november)
        XCTAssertEqual(label(try day(2025, 11, 28)), "atvērts 28.11.2025.")
    }
}
