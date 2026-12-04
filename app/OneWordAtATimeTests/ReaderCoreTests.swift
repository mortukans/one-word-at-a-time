import XCTest
@testable import OneWordAtATime

/// All tests use 300 WPM with punctuation pauses off unless stated, so one word lasts 0.2 s and
/// the last group gets an extra 0.4 s hold.
final class ReaderCoreTests: XCTestCase {

    private let accuracy: Double = 1e-9

    private func plainTokens(_ count: Int) -> [ReaderToken] {
        var result: [ReaderToken] = []
        var index: Int = 0
        while index < count {
            result.append(ReaderToken(text: "w\(index)", pause: .none, paragraphEnd: false))
            index += 1
        }
        return result
    }

    private func makeCore(count: Int, groupSize: Int = 1, wpm: Int = 300, startIndex: Int = 0) -> ReaderCore {
        return ReaderCore(tokens: plainTokens(count), startIndex: startIndex, wpm: wpm, groupSize: groupSize, punctuationPauses: false)
    }

    /// Plays from the current position to completion, ticking exactly at each deadline.
    /// Returns every word shown, in order, and the number of groups shown.
    private func drain(_ core: inout ReaderCore,
                       onAdvance: ((inout ReaderCore, Int, Double) -> Void)? = nil) -> (words: [String], groups: Int) {
        var seen: [String] = []
        var groups: Int = 0
        var now: Double = 0
        core.play(now: now)
        guard core.state == .playing else { return (seen, groups) }
        seen.append(contentsOf: core.currentWords)
        groups = 1
        var steps: Int = 0
        while core.state == .playing {
            steps += 1
            if steps > 200_000 {
                XCTFail("playback did not finish")
                break
            }
            guard let deadline = core.deadline() else {
                XCTFail("playing without a deadline")
                break
            }
            now = max(now, deadline)
            let changed: Bool = core.tick(now: now)
            XCTAssertTrue(changed)
            if core.state == .playing {
                seen.append(contentsOf: core.currentWords)
                groups += 1
                if let callback = onAdvance {
                    callback(&core, steps, now)
                }
            }
        }
        return (seen, groups)
    }

    // MARK: Initial state

    func testEmptyTokensAreIdleWithEmptyGroup() {
        let core = makeCore(count: 0)
        XCTAssertEqual(core.state, .idle)
        XCTAssertEqual(core.tokenCount, 0)
        XCTAssertEqual(core.currentWords, [])
        XCTAssertEqual(core.currentGroup.count, 0)
        XCTAssertEqual(core.progress, 0)
        XCTAssertEqual(core.completedWords, 0)
        XCTAssertEqual(core.resumeIndex, 0)
        XCTAssertNil(core.deadline())
    }

    func testEmptyTokensIgnoreEveryCommand() {
        var core = makeCore(count: 0)
        core.play(now: 0)
        XCTAssertFalse(core.tick(now: 100))
        core.skipBack(now: 0)
        core.skipForward(now: 0)
        core.restart()
        core.seek(to: 5)
        core.setWPM(500, now: 0)
        core.setGroupSize(3)
        core.setPunctuationPauses(true, now: 0)
        XCTAssertEqual(core.state, .idle)
        XCTAssertEqual(core.currentWords, [])
        XCTAssertEqual(core.wpm, 500)
        XCTAssertEqual(core.groupSize, 3)
    }

    func testStartsPausedWithFirstGroupVisible() {
        let core = makeCore(count: 5, groupSize: 2)
        XCTAssertEqual(core.state, .paused)
        XCTAssertEqual(core.currentWords, ["w0", "w1"])
        XCTAssertEqual(core.groupStart, 0)
        XCTAssertEqual(core.groupEnd, 2)
        XCTAssertNil(core.deadline())
    }

    func testStartIndexIsHonoured() {
        let core = makeCore(count: 10, groupSize: 2, startIndex: 4)
        XCTAssertEqual(core.currentWords, ["w4", "w5"])
        XCTAssertEqual(core.resumeIndex, 4)
        XCTAssertEqual(core.completedWords, 4)
        XCTAssertEqual(core.progress, 0.4, accuracy: accuracy)
    }

    func testNegativeStartIndexClampsToZero() {
        let core = makeCore(count: 5, startIndex: -3)
        XCTAssertEqual(core.groupStart, 0)
    }

    func testStartIndexPastEndShowsLastGroupPaused() {
        let core = makeCore(count: 5, groupSize: 2, startIndex: 99)
        XCTAssertEqual(core.state, .paused)
        XCTAssertEqual(core.currentWords, ["w3", "w4"])
        XCTAssertTrue(core.isLastGroup)
    }

    func testInitClampsWPMAndGroupSize() {
        let core = ReaderCore(tokens: plainTokens(3), wpm: 5000, groupSize: 9, punctuationPauses: true)
        XCTAssertEqual(core.wpm, 900)
        XCTAssertEqual(core.groupSize, 5)
        let low = ReaderCore(tokens: plainTokens(3), wpm: 1, groupSize: 0, punctuationPauses: true)
        XCTAssertEqual(low.wpm, 100)
        XCTAssertEqual(low.groupSize, 1)
    }

    // MARK: Exhaustive iteration

    func testEveryGroupSizeAndTokenCountVisitsEachTokenOnceInOrder() {
        let counts: [Int] = [0, 1, 2, 4, 5, 6, 11, 100]
        for size in 1...5 {
            for count in counts {
                var core = makeCore(count: count, groupSize: size)
                let result = drain(&core)
                let expected: [String] = plainTokens(count).map { $0.text }
                XCTAssertEqual(result.words, expected, "size \(size), count \(count)")
                XCTAssertEqual(result.groups, (count + size - 1) / size, "size \(size), count \(count)")
                XCTAssertEqual(core.resumeIndex, count)
                if count == 0 {
                    XCTAssertEqual(core.state, .idle)
                    XCTAssertEqual(core.progress, 0)
                } else {
                    XCTAssertEqual(core.state, .completed)
                    XCTAssertEqual(core.progress, 1)
                    XCTAssertEqual(core.completedWords, count)
                }
            }
        }
    }

    func testTwentyThousandCharacterTextIsVisitedExactlyOnce() {
        var source: String = ""
        var index: Int = 0
        while index < 2_850 {
            source += "word\(index % 10), "
            index += 1
        }
        let tokens: [ReaderToken] = Tokenizer.tokenize(source)
        XCTAssertEqual(tokens.count, 2_850)
        for size in [1, 3, 5] {
            var core = ReaderCore(tokens: tokens, wpm: 900, groupSize: size, punctuationPauses: true)
            let result = drain(&core)
            XCTAssertEqual(result.words, tokens.map { $0.text })
            XCTAssertEqual(core.state, .completed)
        }
    }

    func testWPMChangesMidStreamNeverSkipOrRepeat() {
        var core = makeCore(count: 100, groupSize: 3)
        let result = drain(&core, onAdvance: { (inner: inout ReaderCore, step: Int, now: Double) in
            if step % 4 == 0 {
                inner.setWPM(100 + (step * 75) % 800, now: now + 0.01)
            }
        })
        XCTAssertEqual(result.words, plainTokens(100).map { $0.text })
        XCTAssertEqual(core.state, .completed)
    }

    func testGroupSizeChangesMidStreamNeverSkipOrRepeat() {
        var core = makeCore(count: 100, groupSize: 1)
        let result = drain(&core, onAdvance: { (inner: inout ReaderCore, step: Int, now: Double) in
            inner.setGroupSize(1 + step % 5)
        })
        XCTAssertEqual(result.words, plainTokens(100).map { $0.text })
        XCTAssertEqual(core.state, .completed)
    }

    func testPauseResumeInEveryGroupVisitsEachTokenOnce() {
        var core = makeCore(count: 11, groupSize: 2)
        var now: Double = 0
        var seen: [String] = core.currentWords
        core.play(now: now)
        var rounds: Int = 0
        while core.state != .completed && rounds < 1_000 {
            rounds += 1
            guard let deadline = core.deadline() else {
                XCTFail("playing without a deadline")
                return
            }
            let middle: Double = now + (deadline - now) / 2
            core.pause(now: middle)
            XCTAssertFalse(core.tick(now: middle + 50))
            now = middle + 100
            core.play(now: now)
            guard let resumed = core.deadline() else {
                XCTFail("resumed without a deadline")
                return
            }
            now = resumed
            XCTAssertTrue(core.tick(now: now))
            if core.state == .playing {
                seen.append(contentsOf: core.currentWords)
            }
        }
        XCTAssertEqual(seen, plainTokens(11).map { $0.text })
        XCTAssertEqual(core.state, .completed)
    }

    // MARK: Play, tick, deadline

    func testPlaySetsDeadlineToFullGroupDuration() {
        var core = makeCore(count: 5, groupSize: 2)
        core.play(now: 10)
        XCTAssertEqual(core.state, .playing)
        XCTAssertEqual(core.deadline() ?? -1, 10.4, accuracy: accuracy)
    }

    func testTickBeforeDeadlineDoesNothing() {
        var core = makeCore(count: 5)
        core.play(now: 0)
        XCTAssertFalse(core.tick(now: 0.1))
        XCTAssertEqual(core.groupStart, 0)
        XCTAssertEqual(core.state, .playing)
    }

    func testTickAtDeadlineAdvancesByActualGroupLength() {
        var core = makeCore(count: 5, groupSize: 2)
        core.play(now: 0)
        XCTAssertTrue(core.tick(now: 0.41))
        XCTAssertEqual(core.groupStart, 2)
        XCTAssertEqual(core.groupEnd, 4)
        XCTAssertTrue(core.tick(now: 0.82))
        XCTAssertEqual(core.groupStart, 4)
        XCTAssertEqual(core.groupEnd, 5)
        XCTAssertEqual(core.currentWords, ["w4"])
        XCTAssertTrue(core.isLastGroup)
    }

    func testTickWhilePausedDoesNothing() {
        var core = makeCore(count: 5)
        XCTAssertFalse(core.tick(now: 1_000))
        XCTAssertEqual(core.groupStart, 0)
        XCTAssertEqual(core.state, .paused)
    }

    func testLateTickAdvancesOnlyOneGroupAndSchedulesFromNow() {
        var core = makeCore(count: 10)
        core.play(now: 0)
        XCTAssertTrue(core.tick(now: 10))
        XCTAssertEqual(core.groupStart, 1)
        XCTAssertEqual(core.deadline() ?? -1, 10.2, accuracy: accuracy)
        XCTAssertFalse(core.tick(now: 10))
        XCTAssertFalse(core.tick(now: 10.1))
        XCTAssertEqual(core.groupStart, 1)
    }

    func testSlightlyLateTickKeepsCadenceFromTheMissedDeadline() {
        var core = makeCore(count: 10)
        core.play(now: 0)
        XCTAssertTrue(core.tick(now: 0.21))
        XCTAssertEqual(core.deadline() ?? -1, 0.4, accuracy: accuracy)
    }

    func testProgressCountsOnlyFullyCompletedWords() {
        var core = makeCore(count: 4)
        core.play(now: 0)
        XCTAssertEqual(core.completedWords, 0)
        XCTAssertEqual(core.progress, 0)
        XCTAssertTrue(core.tick(now: 0.2))
        XCTAssertEqual(core.completedWords, 1)
        XCTAssertEqual(core.progress, 0.25, accuracy: accuracy)
    }

    // MARK: Pause and resume

    func testPauseFreezesRemainingTimeAndResumeContinuesIt() {
        var core = makeCore(count: 3)
        core.play(now: 0)
        core.pause(now: 0.05)
        XCTAssertEqual(core.state, .paused)
        XCTAssertNil(core.deadline())
        XCTAssertEqual(core.remainingTime(now: 999), 0.15, accuracy: accuracy)
        core.play(now: 100)
        XCTAssertEqual(core.deadline() ?? -1, 100.15, accuracy: accuracy)
        XCTAssertFalse(core.tick(now: 100.1))
        XCTAssertEqual(core.groupStart, 0)
        XCTAssertTrue(core.tick(now: 100.16))
        XCTAssertEqual(core.groupStart, 1)
    }

    func testPauseKeepsTheVisibleGroup() {
        var core = makeCore(count: 6, groupSize: 2)
        core.play(now: 0)
        XCTAssertTrue(core.tick(now: 0.4))
        core.pause(now: 0.5)
        XCTAssertEqual(core.currentWords, ["w2", "w3"])
        XCTAssertEqual(core.resumeIndex, 2)
        core.play(now: 7)
        XCTAssertEqual(core.currentWords, ["w2", "w3"])
    }

    func testPlayWhilePlayingDoesNotMoveTheDeadline() {
        var core = makeCore(count: 3)
        core.play(now: 0)
        core.play(now: 0.1)
        XCTAssertEqual(core.deadline() ?? -1, 0.2, accuracy: accuracy)
    }

    func testPauseWhilePausedIsHarmless() {
        var core = makeCore(count: 3)
        core.pause(now: 5)
        XCTAssertEqual(core.state, .paused)
        XCTAssertEqual(core.remainingTime(now: 5), 0.2, accuracy: accuracy)
    }

    // MARK: WPM

    func testWPMChangeMidGroupKeepsGroupAndScalesRemainingTime() {
        var core = makeCore(count: 5)
        core.play(now: 0)
        core.setWPM(600, now: 0.1)
        XCTAssertEqual(core.wpm, 600)
        XCTAssertEqual(core.groupStart, 0)
        XCTAssertEqual(core.state, .playing)
        XCTAssertEqual(core.deadline() ?? -1, 0.15, accuracy: accuracy)
    }

    func testSlowerWPMMidGroupExtendsRemainingTime() {
        var core = makeCore(count: 5)
        core.play(now: 0)
        core.setWPM(150, now: 0.15)
        XCTAssertEqual(core.groupStart, 0)
        XCTAssertEqual(core.deadline() ?? -1, 0.25, accuracy: accuracy)
    }

    func testWPMChangeWhilePausedMidGroupScalesFrozenTime() {
        var core = makeCore(count: 5)
        core.play(now: 0)
        core.pause(now: 0.1)
        core.setWPM(600, now: 50)
        XCTAssertEqual(core.groupStart, 0)
        XCTAssertEqual(core.remainingTime(now: 50), 0.05, accuracy: accuracy)
    }

    func testWPMIsClampedAndStepped() {
        var core = makeCore(count: 5)
        core.setWPM(5_000, now: 0)
        XCTAssertEqual(core.wpm, 900)
        core.setWPM(3, now: 0)
        XCTAssertEqual(core.wpm, 100)
        core.setWPM(263, now: 0)
        XCTAssertEqual(core.wpm, 275)
        core.setWPM(262, now: 0)
        XCTAssertEqual(core.wpm, 250)
    }

    func testNextGroupUsesNewWPM() {
        var core = makeCore(count: 5)
        core.play(now: 0)
        core.setWPM(600, now: 0)
        XCTAssertTrue(core.tick(now: 0.1))
        XCTAssertEqual(core.deadline() ?? -1, 0.2, accuracy: accuracy)
    }

    // MARK: Punctuation pauses

    func testPunctuationPauseExtendsGroupEndingASentence() {
        let tokens: [ReaderToken] = [
            ReaderToken(text: "Stop.", pause: .sentence, paragraphEnd: false),
            ReaderToken(text: "go", pause: .none, paragraphEnd: false),
            ReaderToken(text: "on", pause: .none, paragraphEnd: true)
        ]
        var core = ReaderCore(tokens: tokens, wpm: 300, groupSize: 1, punctuationPauses: true)
        core.play(now: 0)
        XCTAssertEqual(core.deadline() ?? -1, 0.2 + ReaderTiming.sentencePause, accuracy: accuracy)
    }

    func testTogglingPunctuationPausesMidGroupScalesRemainingTime() {
        let tokens: [ReaderToken] = [
            ReaderToken(text: "Stop.", pause: .sentence, paragraphEnd: false),
            ReaderToken(text: "go", pause: .none, paragraphEnd: false),
            ReaderToken(text: "on", pause: .none, paragraphEnd: true)
        ]
        var core = ReaderCore(tokens: tokens, wpm: 300, groupSize: 1, punctuationPauses: true)
        core.play(now: 0)
        core.setPunctuationPauses(false, now: 0.225)
        XCTAssertFalse(core.punctuationPauses)
        XCTAssertEqual(core.groupStart, 0)
        XCTAssertEqual(core.deadline() ?? -1, 0.325, accuracy: accuracy)
    }

    // MARK: Group size

    func testGroupSizeChangeWhilePlayingAffectsOnlyTheNextGroup() {
        var core = makeCore(count: 10)
        core.play(now: 0)
        core.setGroupSize(3)
        XCTAssertEqual(core.groupSize, 3)
        XCTAssertEqual(core.currentWords, ["w0"])
        XCTAssertEqual(core.deadline() ?? -1, 0.2, accuracy: accuracy)
        XCTAssertTrue(core.tick(now: 0.2))
        XCTAssertEqual(core.currentWords, ["w1", "w2", "w3"])
    }

    func testGroupSizeChangeWhilePausedMidGroupAffectsOnlyTheNextGroup() {
        var core = makeCore(count: 10)
        core.play(now: 0)
        core.pause(now: 0.1)
        core.setGroupSize(3)
        XCTAssertEqual(core.currentWords, ["w0"])
        XCTAssertEqual(core.remainingTime(now: 0.1), 0.1, accuracy: accuracy)
        core.play(now: 1)
        XCTAssertTrue(core.tick(now: 1.11))
        XCTAssertEqual(core.currentWords, ["w1", "w2", "w3"])
    }

    func testGroupSizeChangeBeforePlaybackReformsThePausedPreview() {
        var core = makeCore(count: 10)
        core.setGroupSize(3)
        XCTAssertEqual(core.currentWords, ["w0", "w1", "w2"])
        XCTAssertEqual(core.remainingTime(now: 0), 0.6, accuracy: accuracy)
        core.setGroupSize(2)
        XCTAssertEqual(core.currentWords, ["w0", "w1"])
    }

    func testGroupSizeIsClamped() {
        var core = makeCore(count: 10)
        core.setGroupSize(12)
        XCTAssertEqual(core.groupSize, 5)
        core.setGroupSize(-4)
        XCTAssertEqual(core.groupSize, 1)
    }

    // MARK: Skip, seek, restart

    func testSkipBackMovesOneGroupAndStopsAtZero() {
        var core = makeCore(count: 10, groupSize: 2, startIndex: 6)
        core.skipBack(now: 0)
        XCTAssertEqual(core.groupStart, 4)
        XCTAssertEqual(core.currentWords, ["w4", "w5"])
        core.skipBack(now: 0)
        core.skipBack(now: 0)
        XCTAssertEqual(core.groupStart, 0)
        core.skipBack(now: 0)
        XCTAssertEqual(core.groupStart, 0)
        XCTAssertEqual(core.state, .paused)
    }

    func testSkipBackNearStartDoesNotUnderflow() {
        var core = makeCore(count: 10, groupSize: 5, startIndex: 2)
        core.skipBack(now: 0)
        XCTAssertEqual(core.groupStart, 0)
        XCTAssertEqual(core.groupEnd, 5)
    }

    func testSkipBackWhilePlayingRestartsThatGroupsDuration() {
        var core = makeCore(count: 10)
        core.play(now: 0)
        XCTAssertTrue(core.tick(now: 0.2))
        core.skipBack(now: 0.3)
        XCTAssertEqual(core.state, .playing)
        XCTAssertEqual(core.groupStart, 0)
        XCTAssertEqual(core.deadline() ?? -1, 0.5, accuracy: accuracy)
    }

    func testSkipBackWhilePausedResetsElapsedTime() {
        var core = makeCore(count: 10, startIndex: 3)
        core.play(now: 0)
        core.pause(now: 0.15)
        core.skipBack(now: 0.15)
        XCTAssertEqual(core.groupStart, 2)
        XCTAssertEqual(core.remainingTime(now: 0.15), 0.2, accuracy: accuracy)
    }

    func testSkipForwardMovesOneGroup() {
        var core = makeCore(count: 10, groupSize: 3)
        core.skipForward(now: 0)
        XCTAssertEqual(core.groupStart, 3)
        XCTAssertEqual(core.groupEnd, 6)
        XCTAssertEqual(core.state, .paused)
    }

    func testSkipForwardOnLastGroupStaysAndDoesNotComplete() {
        var core = makeCore(count: 10, groupSize: 2, startIndex: 8)
        core.skipForward(now: 0)
        XCTAssertEqual(core.groupStart, 8)
        XCTAssertEqual(core.groupEnd, 10)
        XCTAssertEqual(core.state, .paused)
        XCTAssertEqual(core.resumeIndex, 8)
    }

    func testSkipForwardRepeatedlyNeverOverflows() {
        var core = makeCore(count: 7, groupSize: 3)
        for _ in 0..<20 {
            core.skipForward(now: 0)
        }
        XCTAssertEqual(core.groupStart, 6)
        XCTAssertEqual(core.groupEnd, 7)
        XCTAssertEqual(core.state, .paused)
    }

    func testSkipForwardWhilePlayingSchedulesFromNow() {
        var core = makeCore(count: 10)
        core.play(now: 0)
        core.skipForward(now: 0.1)
        XCTAssertEqual(core.groupStart, 1)
        XCTAssertEqual(core.state, .playing)
        XCTAssertEqual(core.deadline() ?? -1, 0.3, accuracy: accuracy)
    }

    func testSeekClampsAndPauses() {
        var core = makeCore(count: 10, groupSize: 2)
        core.play(now: 0)
        core.seek(to: 5)
        XCTAssertEqual(core.state, .paused)
        XCTAssertEqual(core.groupStart, 5)
        core.seek(to: -9)
        XCTAssertEqual(core.groupStart, 0)
        core.seek(to: 500)
        XCTAssertEqual(core.groupStart, 8)
        XCTAssertEqual(core.groupEnd, 10)
    }

    func testRestartGoesToZeroPausedWithFullDuration() {
        var core = makeCore(count: 10, groupSize: 2)
        core.play(now: 0)
        XCTAssertTrue(core.tick(now: 0.4))
        core.pause(now: 0.5)
        core.restart()
        XCTAssertEqual(core.state, .paused)
        XCTAssertEqual(core.groupStart, 0)
        XCTAssertEqual(core.resumeIndex, 0)
        XCTAssertEqual(core.remainingTime(now: 0), 0.4, accuracy: accuracy)
        XCTAssertNil(core.deadline())
    }

    func testRestartWhilePlayingStopsPlayback() {
        var core = makeCore(count: 10)
        core.play(now: 0)
        core.restart()
        XCTAssertEqual(core.state, .paused)
        XCTAssertFalse(core.tick(now: 100))
        XCTAssertEqual(core.groupStart, 0)
    }

    // MARK: Completion

    func testSingleWordCompletesOnlyAfterItsFullDuration() {
        var core = makeCore(count: 1)
        XCTAssertEqual(core.currentWords, ["w0"])
        core.play(now: 0)
        XCTAssertEqual(core.deadline() ?? -1, 0.2 + ReaderTiming.endOfTextHold, accuracy: accuracy)
        XCTAssertFalse(core.tick(now: 0.5))
        XCTAssertEqual(core.state, .playing)
        XCTAssertEqual(core.completedWords, 0)
        XCTAssertEqual(core.resumeIndex, 0)
        XCTAssertTrue(core.tick(now: 0.61))
        XCTAssertEqual(core.state, .completed)
        XCTAssertEqual(core.completedWords, 1)
        XCTAssertEqual(core.progress, 1)
    }

    func testResumeIndexIsGroupStartWhileInProgressAndTokenCountWhenCompleted() {
        var core = makeCore(count: 4, groupSize: 2)
        XCTAssertEqual(core.resumeIndex, 0)
        core.play(now: 0)
        XCTAssertTrue(core.tick(now: 0.4))
        XCTAssertEqual(core.resumeIndex, 2)
        XCTAssertEqual(core.groupEnd, 4)
        XCTAssertFalse(core.tick(now: 0.9))
        XCTAssertEqual(core.resumeIndex, 2)
        XCTAssertTrue(core.tick(now: 1.3))
        XCTAssertEqual(core.state, .completed)
        XCTAssertEqual(core.resumeIndex, 4)
    }

    func testCompletedKeepsLastGroupVisibleAndHasNoDeadline() {
        var core = makeCore(count: 3, groupSize: 2)
        _ = drain(&core)
        XCTAssertEqual(core.state, .completed)
        XCTAssertEqual(core.currentWords, ["w2"])
        XCTAssertNil(core.deadline())
        XCTAssertFalse(core.tick(now: 1_000_000))
    }

    func testPlayFromCompletedIsANoOp() {
        var core = makeCore(count: 2)
        _ = drain(&core)
        core.play(now: 500)
        XCTAssertEqual(core.state, .completed)
        XCTAssertNil(core.deadline())
    }

    func testSkipForwardFromCompletedIsANoOp() {
        var core = makeCore(count: 2)
        _ = drain(&core)
        core.skipForward(now: 500)
        XCTAssertEqual(core.state, .completed)
    }

    func testSkipBackFromCompletedShowsLastGroupPaused() {
        var core = makeCore(count: 7, groupSize: 2)
        _ = drain(&core)
        core.skipBack(now: 500)
        XCTAssertEqual(core.state, .paused)
        XCTAssertEqual(core.groupStart, 5)
        XCTAssertEqual(core.groupEnd, 7)
        XCTAssertEqual(core.resumeIndex, 5)
    }

    func testRestartFromCompletedAllowsReadingAgain() {
        var core = makeCore(count: 3)
        _ = drain(&core)
        core.restart()
        XCTAssertEqual(core.state, .paused)
        XCTAssertEqual(core.resumeIndex, 0)
        XCTAssertEqual(core.progress, 0)
        let again = drain(&core)
        XCTAssertEqual(again.words, ["w0", "w1", "w2"])
        XCTAssertEqual(core.state, .completed)
    }

    func testLastGroupGetsEndOfTextHold() {
        var core = makeCore(count: 2)
        core.play(now: 0)
        XCTAssertTrue(core.tick(now: 0.2))
        XCTAssertTrue(core.isLastGroup)
        XCTAssertEqual(core.deadline() ?? -1, 0.2 + 0.2 + ReaderTiming.endOfTextHold, accuracy: accuracy)
    }
}
