// NewYearTests.swift — everything in the app that depends on the calendar day, over New Year.

import XCTest
@testable import OneWordAtATime

final class NewYearTests: XCTestCase {

    private func calendar(_ zone: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    private func date(_ calendar: Calendar, _ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    func testDailyPicksChangeOnceAtMidnightOnNewYear() {
        for zone in ["Europe/Riga", "America/Los_Angeles", "Pacific/Auckland", "UTC"] {
            let c = calendar(zone)
            let morning = CatalogRepository.dayIndex(for: date(c, 2026, 12, 31, 0, 1), calendar: c)
            let evening = CatalogRepository.dayIndex(for: date(c, 2026, 12, 31, 23, 59), calendar: c)
            let newYear = CatalogRepository.dayIndex(for: date(c, 2027, 1, 1, 0, 1), calendar: c)
            XCTAssertEqual(morning, evening, zone)
            XCTAssertEqual(newYear, evening + 1, zone)
        }
    }

    func testLastOpenedLabelAcrossNewYear() {
        let c = calendar("Europe/Riga")
        let now = date(c, 2027, 1, 1, 0, 10)
        func label(_ opened: Date) -> String {
            return LibraryFormat.lastOpenedLabel(opened, now: now, calendar: c)
        }
        XCTAssertEqual(label(date(c, 2027, 1, 1, 0, 1)), "opened today")
        XCTAssertEqual(label(date(c, 2026, 12, 31, 23, 55)), "opened yesterday")
        XCTAssertEqual(label(date(c, 2026, 12, 29, 12)), "opened Tuesday")
        XCTAssertEqual(label(date(c, 2026, 12, 20, 12)), "opened 20 Dec 2026")
    }

    @MainActor
    func testHistoryKeepsItsOrderAcrossNewYear() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("newyear-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let c = calendar("Europe/Riga")
        let store = LibraryStore(directory: folder)
        for (key, day) in [("old", date(c, 2026, 12, 31, 23, 59)), ("new", date(c, 2027, 1, 1, 0, 1))] {
            store.saveProgress(ReadingProgress(contentKey: key, contentRevision: 1, resumeWordIndex: 3, tokenCountAtSave: 9,
                                               isCompleted: false, lastReadAt: day, accumulatedReadSeconds: 1))
        }
        XCTAssertEqual(LibraryStore(directory: folder).historyKeys(), ["new", "old"])
    }
}
