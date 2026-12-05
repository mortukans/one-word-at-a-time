// ReaderDragInterpreterTests.swift — the reader's drag rules (spec §6): axis lock after 12 pt,
// 28 pt per 25-WPM step, 44 pt per word, left-edge starts ignored, direction preference.

import XCTest
import CoreGraphics
@testable import OneWordAtATime

final class ReaderDragInterpreterTests: XCTestCase {

    private func started(startX: CGFloat = 200, swipeLeftIsFaster: Bool = true) -> ReaderDragInterpreter {
        var interpreter: ReaderDragInterpreter = ReaderDragInterpreter()
        interpreter.begin(startX: startX, swipeLeftIsFaster: swipeLeftIsFaster)
        return interpreter
    }

    // MARK: Axis lock

    func testNothingHappensBeforeTwelvePoints() {
        var interpreter: ReaderDragInterpreter = started()
        let steps: ReaderDragSteps = interpreter.update(translation: CGSize(width: -11, height: 0))
        XCTAssertEqual(steps, ReaderDragSteps.none)
        XCTAssertEqual(interpreter.axis, ReaderDragAxis.undecided)
        XCTAssertTrue(interpreter.isTap)
    }

    func testAxisLocksHorizontalAfterTwelvePoints() {
        var interpreter: ReaderDragInterpreter = started()
        _ = interpreter.update(translation: CGSize(width: -12, height: 3))
        XCTAssertEqual(interpreter.axis, ReaderDragAxis.horizontal)
        XCTAssertFalse(interpreter.isTap)
    }

    func testAxisLocksVerticalAfterTwelvePoints() {
        var interpreter: ReaderDragInterpreter = started()
        _ = interpreter.update(translation: CGSize(width: 2, height: -13))
        XCTAssertEqual(interpreter.axis, ReaderDragAxis.vertical)
    }

    func testEqualTravelOnBothAxesLocksHorizontal() {
        var interpreter: ReaderDragInterpreter = started()
        _ = interpreter.update(translation: CGSize(width: 9, height: 9))
        XCTAssertEqual(interpreter.axis, ReaderDragAxis.horizontal)
    }

    func testHorizontalLockIgnoresLaterVerticalTravel() {
        var interpreter: ReaderDragInterpreter = started()
        _ = interpreter.update(translation: CGSize(width: -14, height: 0))
        let steps: ReaderDragSteps = interpreter.update(translation: CGSize(width: -14, height: -300))
        XCTAssertEqual(interpreter.axis, ReaderDragAxis.horizontal)
        XCTAssertEqual(steps.wordSteps, 0)
        XCTAssertEqual(steps.wpmSteps, 0)
    }

    func testVerticalLockIgnoresLaterHorizontalTravel() {
        var interpreter: ReaderDragInterpreter = started()
        _ = interpreter.update(translation: CGSize(width: 0, height: 14))
        let steps: ReaderDragSteps = interpreter.update(translation: CGSize(width: -300, height: 14))
        XCTAssertEqual(interpreter.axis, ReaderDragAxis.vertical)
        XCTAssertEqual(steps, ReaderDragSteps.none)
    }

    // MARK: Speed steps

    func testNoSpeedStepBelowTwentyEightPoints() {
        var interpreter: ReaderDragInterpreter = started()
        let steps: ReaderDragSteps = interpreter.update(translation: CGSize(width: -27.5, height: 0))
        XCTAssertEqual(interpreter.axis, ReaderDragAxis.horizontal)
        XCTAssertEqual(steps, ReaderDragSteps.none)
    }

    func testTwentyEightPointsLeftIsOneStepFaster() {
        var interpreter: ReaderDragInterpreter = started()
        let steps: ReaderDragSteps = interpreter.update(translation: CGSize(width: -28, height: 0))
        XCTAssertEqual(steps, ReaderDragSteps(wpmSteps: 1, wordSteps: 0))
    }

    func testTwentyEightPointsRightIsOneStepSlower() {
        var interpreter: ReaderDragInterpreter = started()
        let steps: ReaderDragSteps = interpreter.update(translation: CGSize(width: 28, height: 0))
        XCTAssertEqual(steps, ReaderDragSteps(wpmSteps: -1, wordSteps: 0))
    }

    func testStepsAreReportedOnceAsTravelGrows() {
        var interpreter: ReaderDragInterpreter = started()
        let first: ReaderDragSteps = interpreter.update(translation: CGSize(width: -28, height: 0))
        let second: ReaderDragSteps = interpreter.update(translation: CGSize(width: -40, height: 0))
        let third: ReaderDragSteps = interpreter.update(translation: CGSize(width: -56, height: 0))
        let fourth: ReaderDragSteps = interpreter.update(translation: CGSize(width: -140, height: 0))
        XCTAssertEqual(first.wpmSteps, 1)
        XCTAssertEqual(second.wpmSteps, 0)
        XCTAssertEqual(third.wpmSteps, 1)
        XCTAssertEqual(fourth.wpmSteps, 3)
    }

    func testRemainderAccumulatesAcrossSmallDeltas() {
        var interpreter: ReaderDragInterpreter = started()
        var total: Int = 0
        var updatesWithSteps: Int = 0
        // 84 moves of one point = 84 pt = exactly three steps.
        for _ in 0..<84 {
            let steps: ReaderDragSteps = interpreter.move(by: CGSize(width: -1, height: 0))
            total += steps.wpmSteps
            if !steps.isEmpty {
                updatesWithSteps += 1
            }
            XCTAssertEqual(steps.wordSteps, 0)
        }
        XCTAssertEqual(total, 3)
        XCTAssertEqual(updatesWithSteps, 3)
    }

    func testUnevenSmallDeltasKeepTheirRemainder() {
        var interpreter: ReaderDragInterpreter = started()
        var total: Int = 0
        // 17 moves of five points = 85 pt = three steps and one point left over.
        for _ in 0..<17 {
            total += interpreter.move(by: CGSize(width: -5, height: 0)).wpmSteps
        }
        XCTAssertEqual(total, 3)
        // 27 more points reach 112 pt = the fourth step.
        total += interpreter.move(by: CGSize(width: -26, height: 0)).wpmSteps
        XCTAssertEqual(total, 3)
        total += interpreter.move(by: CGSize(width: -1, height: 0)).wpmSteps
        XCTAssertEqual(total, 4)
    }

    func testDraggingBackUndoesSteps() {
        var interpreter: ReaderDragInterpreter = started()
        var total: Int = 0
        total += interpreter.update(translation: CGSize(width: -60, height: 0)).wpmSteps
        XCTAssertEqual(total, 2)
        total += interpreter.update(translation: CGSize(width: 0, height: 0)).wpmSteps
        XCTAssertEqual(total, 0)
        total += interpreter.update(translation: CGSize(width: 30, height: 0)).wpmSteps
        XCTAssertEqual(total, -1)
    }

    // MARK: Direction preference

    func testDirectionFlipsWhenSwipeLeftIsNotFaster() {
        var leftward: ReaderDragInterpreter = started(swipeLeftIsFaster: false)
        let leftSteps: ReaderDragSteps = leftward.update(translation: CGSize(width: -28, height: 0))
        XCTAssertEqual(leftSteps, ReaderDragSteps(wpmSteps: -1, wordSteps: 0))

        var rightward: ReaderDragInterpreter = started(swipeLeftIsFaster: false)
        let rightSteps: ReaderDragSteps = rightward.update(translation: CGSize(width: 56, height: 0))
        XCTAssertEqual(rightSteps, ReaderDragSteps(wpmSteps: 2, wordSteps: 0))
    }

    func testDirectionPreferenceDoesNotAffectWords() {
        var interpreter: ReaderDragInterpreter = started(swipeLeftIsFaster: false)
        let steps: ReaderDragSteps = interpreter.update(translation: CGSize(width: 0, height: -44))
        XCTAssertEqual(steps, ReaderDragSteps(wpmSteps: 0, wordSteps: 1))
    }

    // MARK: Word steps

    func testNoWordStepBelowFortyFourPoints() {
        var interpreter: ReaderDragInterpreter = started()
        let steps: ReaderDragSteps = interpreter.update(translation: CGSize(width: 0, height: -43.5))
        XCTAssertEqual(interpreter.axis, ReaderDragAxis.vertical)
        XCTAssertEqual(steps, ReaderDragSteps.none)
    }

    func testFortyFourPointsUpIsOneMoreWord() {
        var interpreter: ReaderDragInterpreter = started()
        let first: ReaderDragSteps = interpreter.update(translation: CGSize(width: 0, height: -44))
        let second: ReaderDragSteps = interpreter.update(translation: CGSize(width: 0, height: -87))
        let third: ReaderDragSteps = interpreter.update(translation: CGSize(width: 0, height: -88))
        XCTAssertEqual(first, ReaderDragSteps(wpmSteps: 0, wordSteps: 1))
        XCTAssertEqual(second, ReaderDragSteps.none)
        XCTAssertEqual(third, ReaderDragSteps(wpmSteps: 0, wordSteps: 1))
    }

    func testFortyFourPointsDownIsOneFewerWord() {
        var interpreter: ReaderDragInterpreter = started()
        let steps: ReaderDragSteps = interpreter.update(translation: CGSize(width: 0, height: 132))
        XCTAssertEqual(steps, ReaderDragSteps(wpmSteps: 0, wordSteps: -3))
    }

    func testWordRemainderAccumulatesAcrossSmallDeltas() {
        var interpreter: ReaderDragInterpreter = started()
        var total: Int = 0
        // 44 moves of two points = 88 pt = two words.
        for _ in 0..<44 {
            let steps: ReaderDragSteps = interpreter.move(by: CGSize(width: 0, height: -2))
            total += steps.wordSteps
            XCTAssertEqual(steps.wpmSteps, 0)
        }
        XCTAssertEqual(total, 2)
    }

    // MARK: Left edge

    func testDragStartingAtTheLeftEdgeIsIgnored() {
        var interpreter: ReaderDragInterpreter = started(startX: 23)
        XCTAssertTrue(interpreter.isIgnored)
        let horizontal: ReaderDragSteps = interpreter.update(translation: CGSize(width: 200, height: 0))
        XCTAssertEqual(horizontal, ReaderDragSteps.none)
        XCTAssertEqual(interpreter.axis, ReaderDragAxis.undecided)
        // It travelled, so it is not a tap either.
        XCTAssertFalse(interpreter.isTap)
    }

    func testLeftEdgeZoneAlsoIgnoresVerticalDrags() {
        var interpreter: ReaderDragInterpreter = started(startX: 0)
        let steps: ReaderDragSteps = interpreter.update(translation: CGSize(width: 0, height: -200))
        XCTAssertEqual(steps, ReaderDragSteps.none)
        XCTAssertEqual(interpreter.axis, ReaderDragAxis.undecided)
    }

    func testDragStartingTwentyFourPointsInIsNotIgnored() {
        var interpreter: ReaderDragInterpreter = started(startX: 24)
        XCTAssertFalse(interpreter.isIgnored)
        let steps: ReaderDragSteps = interpreter.update(translation: CGSize(width: -28, height: 0))
        XCTAssertEqual(steps.wpmSteps, 1)
    }

    func testTouchAtTheLeftEdgeWithoutTravelIsStillATap() {
        var interpreter: ReaderDragInterpreter = started(startX: 10)
        _ = interpreter.update(translation: CGSize(width: 1, height: 1))
        XCTAssertTrue(interpreter.isTap)
    }

    // MARK: Lifecycle

    func testUpdatesBeforeBeginDoNothing() {
        var interpreter: ReaderDragInterpreter = ReaderDragInterpreter()
        let steps: ReaderDragSteps = interpreter.update(translation: CGSize(width: -200, height: 0))
        XCTAssertEqual(steps, ReaderDragSteps.none)
        XCTAssertFalse(interpreter.isActive)
        XCTAssertFalse(interpreter.isTap)
    }

    func testEndResetsEverything() {
        var interpreter: ReaderDragInterpreter = started()
        _ = interpreter.update(translation: CGSize(width: -100, height: 0))
        interpreter.end()
        XCTAssertFalse(interpreter.isActive)
        XCTAssertEqual(interpreter.axis, ReaderDragAxis.undecided)
        XCTAssertEqual(interpreter.translation, CGSize.zero)

        // A new gesture starts counting from zero and may pick the other axis.
        interpreter.begin(startX: 200, swipeLeftIsFaster: true)
        let steps: ReaderDragSteps = interpreter.update(translation: CGSize(width: 0, height: -44))
        XCTAssertEqual(interpreter.axis, ReaderDragAxis.vertical)
        XCTAssertEqual(steps, ReaderDragSteps(wpmSteps: 0, wordSteps: 1))
    }

    func testWholeStepsRoundsTowardsZero() {
        XCTAssertEqual(ReaderDragInterpreter.wholeSteps(27.9, per: 28), 0)
        XCTAssertEqual(ReaderDragInterpreter.wholeSteps(-27.9, per: 28), 0)
        XCTAssertEqual(ReaderDragInterpreter.wholeSteps(28, per: 28), 1)
        XCTAssertEqual(ReaderDragInterpreter.wholeSteps(-56, per: 28), -2)
        XCTAssertEqual(ReaderDragInterpreter.wholeSteps(100, per: 0), 0)
    }

    // MARK: Strings

    func testElapsedLabel() {
        XCTAssertNil(ReaderFormat.elapsedLabel(seconds: 5))
        XCTAssertEqual(ReaderFormat.elapsedLabel(seconds: 45), "Read in 45 s")
        XCTAssertEqual(ReaderFormat.elapsedLabel(seconds: 180), "Read in 3 min")
        XCTAssertEqual(ReaderFormat.elapsedLabel(seconds: 200), "Read in 3 min 20 s")
    }

    func testStatusAndSpokenValues() {
        XCTAssertEqual(ReaderFormat.status(completed: 42, total: 310, progress: 42.0 / 310.0), "42 / 310 words · 14%")
        XCTAssertEqual(ReaderFormat.wpmSpoken(250), "250 words per minute")
        XCTAssertEqual(ReaderFormat.wordsSpoken(3), "3 words on screen")
        XCTAssertEqual(ReaderFormat.wordsSpoken(1), "1 word on screen")
        XCTAssertEqual(ReaderFormat.wordsShort(1), "1 word")
        XCTAssertEqual(ReaderFormat.wordsShort(3), "3 words")
    }
}
