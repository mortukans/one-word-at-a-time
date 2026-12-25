import XCTest
@testable import OneWordAtATime

/// A hand-driven monotonic clock. The injected sleeper advances it instead of really sleeping.
/// Each sleep consumes one permit; with no permits left the sleeper parks until it is cancelled
/// or more permits are added, which lets a test stop playback at an exact group.
private final class FakeClock: @unchecked Sendable {
    private let lock = NSLock()
    private var time: Double = 0
    private var permits: Int

    init(permits: Int) {
        self.permits = permits
    }

    var now: Double {
        lock.lock()
        defer { lock.unlock() }
        return time
    }

    func advance(by seconds: Double) {
        lock.lock()
        time += seconds
        lock.unlock()
    }

    func addPermits(_ count: Int) {
        lock.lock()
        permits += count
        lock.unlock()
    }

    func takePermit() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if permits > 0 {
            permits -= 1
            return true
        }
        return false
    }
}

@MainActor
private final class RecordingSink: ReaderProgressSink {
    var saved: [ReadingProgress] = []

    func saveProgress(_ progress: ReadingProgress) {
        saved.append(progress)
    }
}

/// 300 WPM, group size 1, punctuation pauses off unless stated: 0.2 s per word, +0.4 s at the end.
@MainActor
final class ReaderSessionTests: XCTestCase {

    private static let unlimited: Int = 1_000_000

    private func makeContent(_ body: String, revision: Int = 3) -> ReadableContent {
        return ReadableContent(key: "user:test", title: "Test", attribution: "Your text", body: body, revision: revision)
    }

    private func numberedBody(_ count: Int) -> String {
        var parts: [String] = []
        var index: Int = 0
        while index < count {
            parts.append("w\(index)")
            index += 1
        }
        return parts.joined(separator: " ")
    }

    private func makeSession(body: String,
                             clock: FakeClock,
                             sink: RecordingSink?,
                             startIndex: Int = 0,
                             wpm: Int = 300,
                             groupSize: Int = 1,
                             priorReadSeconds: Double = 0) -> ReaderSession {
        let sleeper: @Sendable (Double) async -> Void = { seconds in
            var hasPermit: Bool = false
            while !hasPermit {
                if Task.isCancelled { return }
                hasPermit = clock.takePermit()
                if !hasPermit {
                    try? await Task.sleep(nanoseconds: 1_000_000)
                }
            }
            clock.advance(by: seconds)
            await Task.yield()
        }
        return ReaderSession(content: makeContent(body),
                             startIndex: startIndex,
                             wpm: wpm,
                             groupSize: groupSize,
                             punctuationPauses: false,
                             priorReadSeconds: priorReadSeconds,
                             sink: sink,
                             clock: { clock.now },
                             sleeper: sleeper)
    }

    /// Lets the session's task run until `condition` holds. Polls; never waits for word durations.
    private func waitUntil(_ condition: () -> Bool) async -> Bool {
        var spins: Int = 0
        while spins < 20_000 {
            if condition() { return true }
            await Task.yield()
            spins += 1
        }
        var naps: Int = 0
        while naps < 3_000 {
            if condition() { return true }
            try? await Task.sleep(nanoseconds: 1_000_000)
            naps += 1
        }
        return condition()
    }

    /// Gives any stale task a real chance to run.
    private func settle() async {
        var naps: Int = 0
        while naps < 20 {
            await Task.yield()
            try? await Task.sleep(nanoseconds: 1_000_000)
            naps += 1
        }
    }

    // MARK: Initial state

    func testInitialStateShowsFirstWordPaused() {
        let clock = FakeClock(permits: 0)
        let session = makeSession(body: "one two three", clock: clock, sink: nil)
        XCTAssertEqual(session.words, ["one"])
        XCTAssertEqual(session.state, .paused)
        XCTAssertEqual(session.tokenCount, 3)
        XCTAssertEqual(session.completedWords, 0)
        XCTAssertEqual(session.progress, 0)
        XCTAssertEqual(session.wpm, 300)
        XCTAssertEqual(session.groupSize, 1)
        XCTAssertFalse(session.isEmpty)
    }

    func testStartIndexAndPriorReadSecondsAreRestored() {
        let clock = FakeClock(permits: 0)
        let session = makeSession(body: numberedBody(10), clock: clock, sink: nil, startIndex: 4, priorReadSeconds: 12.5)
        XCTAssertEqual(session.words, ["w4"])
        XCTAssertEqual(session.completedWords, 4)
        XCTAssertEqual(session.progress, 0.4, accuracy: 1e-9)
        XCTAssertEqual(session.elapsedReadSeconds, 12.5, accuracy: 1e-9)
    }

    func testEmptyContentIsInertAndNeverPersists() {
        let clock = FakeClock(permits: ReaderSessionTests.unlimited)
        let sink = RecordingSink()
        let session = makeSession(body: "  \n ", clock: clock, sink: sink)
        XCTAssertTrue(session.isEmpty)
        XCTAssertEqual(session.state, .idle)
        XCTAssertEqual(session.words, [])
        session.play()
        session.togglePlay()
        session.skipForward()
        session.skipBack()
        session.restart()
        session.suspend()
        XCTAssertEqual(session.state, .idle)
        XCTAssertEqual(sink.saved.count, 0)
    }

    // MARK: Playback

    func testPlaysToCompletionAndPersistsCompletedState() async {
        let clock = FakeClock(permits: ReaderSessionTests.unlimited)
        let sink = RecordingSink()
        let session = makeSession(body: "one two three", clock: clock, sink: sink)
        session.play()
        XCTAssertEqual(session.state, .playing)
        let finished = await waitUntil { session.state == .completed }
        XCTAssertTrue(finished)
        XCTAssertEqual(session.completedWords, 3)
        XCTAssertEqual(session.progress, 1)
        XCTAssertEqual(session.words, ["three"])
        XCTAssertEqual(session.elapsedReadSeconds, 1.0, accuracy: 1e-6)
        XCTAssertEqual(clock.now, 1.0, accuracy: 1e-6)

        XCTAssertEqual(sink.saved.count, 1)
        let last = sink.saved.last
        XCTAssertEqual(last?.contentKey, "user:test")
        XCTAssertEqual(last?.contentRevision, 3)
        XCTAssertEqual(last?.resumeWordIndex, 3)
        XCTAssertEqual(last?.tokenCountAtSave, 3)
        XCTAssertEqual(last?.isCompleted, true)
        XCTAssertEqual(last?.accumulatedReadSeconds ?? -1, 1.0, accuracy: 1e-6)
    }

    func testSingleWordTextCompletesAfterItsFullDuration() async {
        let clock = FakeClock(permits: ReaderSessionTests.unlimited)
        let sink = RecordingSink()
        let session = makeSession(body: "Hello", clock: clock, sink: sink)
        XCTAssertEqual(session.words, ["Hello"])
        session.play()
        let finished = await waitUntil { session.state == .completed }
        XCTAssertTrue(finished)
        XCTAssertEqual(clock.now, 0.6, accuracy: 1e-6)
        XCTAssertEqual(sink.saved.last?.resumeWordIndex, 1)
    }

    func testEachSleepAdvancesExactlyOneGroup() async {
        let clock = FakeClock(permits: 0)
        let session = makeSession(body: "one two three four", clock: clock, sink: nil)
        session.play()
        await settle()
        XCTAssertEqual(session.words, ["one"])
        XCTAssertEqual(session.completedWords, 0)

        clock.addPermits(1)
        let first = await waitUntil { session.completedWords == 1 }
        XCTAssertTrue(first)
        XCTAssertEqual(session.words, ["two"])

        clock.addPermits(1)
        let second = await waitUntil { session.completedWords == 2 }
        XCTAssertTrue(second)
        XCTAssertEqual(session.words, ["three"])

        await settle()
        XCTAssertEqual(session.completedWords, 2)
        XCTAssertEqual(session.state, .playing)
        session.suspend()
    }

    func testGroupsOfThreeAreShownTogether() async {
        let clock = FakeClock(permits: 1)
        let session = makeSession(body: numberedBody(7), clock: clock, sink: nil, groupSize: 3)
        XCTAssertEqual(session.words, ["w0", "w1", "w2"])
        session.play()
        let advanced = await waitUntil { session.completedWords == 3 }
        XCTAssertTrue(advanced)
        XCTAssertEqual(session.words, ["w3", "w4", "w5"])
        session.suspend()
    }

    // MARK: Pause, suspend, cancellation

    func testPausePersistsGroupStartAndStopsTheLoop() async {
        let clock = FakeClock(permits: 2)
        let sink = RecordingSink()
        let session = makeSession(body: numberedBody(6), clock: clock, sink: sink)
        session.play()
        let reached = await waitUntil { session.completedWords == 2 }
        XCTAssertTrue(reached)

        session.pause()
        XCTAssertEqual(session.state, .paused)
        XCTAssertEqual(sink.saved.count, 1)
        XCTAssertEqual(sink.saved.last?.resumeWordIndex, 2)
        XCTAssertEqual(sink.saved.last?.tokenCountAtSave, 6)
        XCTAssertEqual(sink.saved.last?.isCompleted, false)

        clock.addPermits(50)
        await settle()
        XCTAssertEqual(session.completedWords, 2)
        XCTAssertEqual(session.words, ["w2"])
        XCTAssertEqual(session.state, .paused)
    }

    func testResumeAfterPauseNeitherSkipsNorRepeats() async {
        let clock = FakeClock(permits: 1)
        let session = makeSession(body: numberedBody(4), clock: clock, sink: nil)
        session.play()
        let reached = await waitUntil { session.completedWords == 1 }
        XCTAssertTrue(reached)
        session.pause()
        XCTAssertEqual(session.words, ["w1"])

        // Let the cancelled task exit before a permit exists for it to take.
        await settle()
        clock.addPermits(1)
        session.play()
        XCTAssertEqual(session.words, ["w1"])
        let next = await waitUntil { session.completedWords == 2 }
        XCTAssertTrue(next)
        XCTAssertEqual(session.words, ["w2"])
        session.suspend()
    }

    func testSuspendWhilePlayingPausesAndPersists() async {
        let clock = FakeClock(permits: 0)
        let sink = RecordingSink()
        let session = makeSession(body: numberedBody(5), clock: clock, sink: sink)
        session.play()
        session.suspend()
        XCTAssertEqual(session.state, .paused)
        XCTAssertEqual(sink.saved.count, 1)
        XCTAssertEqual(sink.saved.last?.resumeWordIndex, 0)

        clock.addPermits(50)
        await settle()
        XCTAssertEqual(session.completedWords, 0)
        XCTAssertEqual(session.state, .paused)
    }

    func testSuspendWhilePausedStillPersists() {
        let clock = FakeClock(permits: 0)
        let sink = RecordingSink()
        let session = makeSession(body: numberedBody(5), clock: clock, sink: sink, startIndex: 2)
        session.suspend()
        XCTAssertEqual(sink.saved.count, 1)
        XCTAssertEqual(sink.saved.last?.resumeWordIndex, 2)
    }

    func testRepeatedPlayDoesNotCreateDuplicateTicks() async {
        let clock = FakeClock(permits: 0)
        let session = makeSession(body: numberedBody(10), clock: clock, sink: nil)
        session.play()
        session.play()
        session.pause()
        session.play()
        session.play()
        await settle()
        clock.addPermits(1)
        let advanced = await waitUntil { session.completedWords >= 1 }
        XCTAssertTrue(advanced)
        await settle()
        XCTAssertEqual(session.completedWords, 1)
        session.suspend()
    }

    func testSessionIsReleasedWhilePlaying() async {
        let clock = FakeClock(permits: 0)
        var session: ReaderSession? = makeSession(body: numberedBody(10), clock: clock, sink: nil)
        weak var weakSession: ReaderSession? = session
        session?.play()
        await settle()
        session = nil
        await settle()
        XCTAssertNil(weakSession)
        clock.addPermits(5)
        await settle()
    }

    // MARK: Automatic saving

    func testPersistsEveryEightAdvancesAndOnCompletion() async {
        let clock = FakeClock(permits: ReaderSessionTests.unlimited)
        let sink = RecordingSink()
        let session = makeSession(body: numberedBody(20), clock: clock, sink: sink)
        session.play()
        let finished = await waitUntil { session.state == .completed }
        XCTAssertTrue(finished)
        XCTAssertEqual(sink.saved.map { $0.resumeWordIndex }, [8, 16, 20])
        XCTAssertEqual(sink.saved.map { $0.isCompleted }, [false, false, true])
    }

    func testPersistBuildsRecordFromContentAndCursor() {
        let clock = FakeClock(permits: 0)
        let sink = RecordingSink()
        let session = makeSession(body: numberedBody(9), clock: clock, sink: sink, startIndex: 5, priorReadSeconds: 7)
        session.persist()
        XCTAssertEqual(sink.saved.count, 1)
        let record = sink.saved[0]
        XCTAssertEqual(record.contentKey, "user:test")
        XCTAssertEqual(record.contentRevision, 3)
        XCTAssertEqual(record.resumeWordIndex, 5)
        XCTAssertEqual(record.tokenCountAtSave, 9)
        XCTAssertFalse(record.isCompleted)
        XCTAssertEqual(record.accumulatedReadSeconds, 7, accuracy: 1e-9)
    }

    func testRelaunchResumesFromPersistedCursor() async {
        let clock = FakeClock(permits: 3)
        let sink = RecordingSink()
        let body = numberedBody(8)
        let first = makeSession(body: body, clock: clock, sink: sink)
        first.play()
        let reached = await waitUntil { first.completedWords == 3 }
        XCTAssertTrue(reached)
        first.suspend()
        guard let saved = sink.saved.last else {
            XCTFail("nothing was persisted")
            return
        }

        let secondClock = FakeClock(permits: 0)
        let second = makeSession(body: body,
                                 clock: secondClock,
                                 sink: sink,
                                 startIndex: saved.resumeWordIndex,
                                 priorReadSeconds: saved.accumulatedReadSeconds)
        XCTAssertEqual(second.words, ["w3"])
        XCTAssertEqual(second.completedWords, 3)
        XCTAssertEqual(second.state, .paused)
    }

    // MARK: Read time

    func testReadTimeAccumulatesOnlyWhilePlaying() {
        let clock = FakeClock(permits: 0)
        let session = makeSession(body: numberedBody(5), clock: clock, sink: nil, priorReadSeconds: 10)
        clock.advance(by: 3)
        session.play()
        clock.advance(by: 0.1)
        session.pause()
        XCTAssertEqual(session.elapsedReadSeconds, 10.1, accuracy: 1e-9)
        clock.advance(by: 500)
        session.play()
        clock.advance(by: 0.05)
        session.pause()
        XCTAssertEqual(session.elapsedReadSeconds, 10.15, accuracy: 1e-9)
    }

    // MARK: Settings

    func testSetWPMClampsAndSteps() {
        let clock = FakeClock(permits: 0)
        let session = makeSession(body: numberedBody(5), clock: clock, sink: nil)
        session.setWPM(5_000)
        XCTAssertEqual(session.wpm, 900)
        session.setWPM(10)
        XCTAssertEqual(session.wpm, 100)
        session.setWPM(263)
        XCTAssertEqual(session.wpm, 275)
    }

    func testStepWPMMovesInStepsOfTwentyFive() {
        let clock = FakeClock(permits: 0)
        let session = makeSession(body: numberedBody(5), clock: clock, sink: nil)
        session.stepWPM(by: 2)
        XCTAssertEqual(session.wpm, 350)
        session.stepWPM(by: -3)
        XCTAssertEqual(session.wpm, 275)
        session.stepWPM(by: -100)
        XCTAssertEqual(session.wpm, 100)
    }

    func testWPMChangeWhilePlayingKeepsTheGroup() async {
        let clock = FakeClock(permits: 0)
        let session = makeSession(body: numberedBody(5), clock: clock, sink: nil)
        session.play()
        clock.advance(by: 0.1)
        session.setWPM(600)
        XCTAssertEqual(session.words, ["w0"])
        XCTAssertEqual(session.state, .playing)
        await settle()
        clock.addPermits(1)
        let advanced = await waitUntil { session.completedWords == 1 }
        XCTAssertTrue(advanced)
        XCTAssertEqual(clock.now, 0.15, accuracy: 1e-6)
        session.suspend()
    }

    func testGroupSizeChangeBeforePlaybackUpdatesThePreview() {
        let clock = FakeClock(permits: 0)
        let session = makeSession(body: numberedBody(8), clock: clock, sink: nil)
        session.setGroupSize(3)
        XCTAssertEqual(session.groupSize, 3)
        XCTAssertEqual(session.words, ["w0", "w1", "w2"])
        session.stepGroupSize(by: -1)
        XCTAssertEqual(session.words, ["w0", "w1"])
        session.stepGroupSize(by: 50)
        XCTAssertEqual(session.groupSize, 5)
    }

    func testGroupSizeChangeWhilePlayingAppliesToNextGroup() async {
        let clock = FakeClock(permits: 0)
        let session = makeSession(body: numberedBody(8), clock: clock, sink: nil)
        session.play()
        session.setGroupSize(3)
        XCTAssertEqual(session.words, ["w0"])
        clock.addPermits(1)
        let advanced = await waitUntil { session.completedWords == 1 }
        XCTAssertTrue(advanced)
        XCTAssertEqual(session.words, ["w1", "w2", "w3"])
        session.suspend()
    }

    // MARK: Navigation

    func testSkipForwardAndBackWhilePaused() {
        let clock = FakeClock(permits: 0)
        let session = makeSession(body: numberedBody(3), clock: clock, sink: nil)
        session.skipBack()
        XCTAssertEqual(session.words, ["w0"])
        session.skipForward()
        XCTAssertEqual(session.words, ["w1"])
        session.skipForward()
        session.skipForward()
        session.skipForward()
        XCTAssertEqual(session.words, ["w2"])
        XCTAssertEqual(session.state, .paused)
        XCTAssertEqual(session.completedWords, 2)
        session.skipBack()
        XCTAssertEqual(session.words, ["w1"])
    }

    func testRestartStopsPlaybackAndReturnsToStart() async {
        let clock = FakeClock(permits: 2)
        let session = makeSession(body: numberedBody(6), clock: clock, sink: nil)
        session.play()
        let reached = await waitUntil { session.completedWords == 2 }
        XCTAssertTrue(reached)
        session.restart()
        XCTAssertEqual(session.state, .paused)
        XCTAssertEqual(session.words, ["w0"])
        XCTAssertEqual(session.progress, 0)
        clock.addPermits(50)
        await settle()
        XCTAssertEqual(session.completedWords, 0)
    }

    func testRestartAfterCompletionAllowsPlayingAgain() async {
        let clock = FakeClock(permits: ReaderSessionTests.unlimited)
        let session = makeSession(body: "one two", clock: clock, sink: nil)
        session.play()
        let finished = await waitUntil { session.state == .completed }
        XCTAssertTrue(finished)
        session.play()
        XCTAssertEqual(session.state, .completed)
        session.togglePlay()
        XCTAssertEqual(session.state, .completed)

        session.restart()
        XCTAssertEqual(session.state, .paused)
        XCTAssertEqual(session.words, ["one"])
        session.play()
        let again = await waitUntil { session.state == .completed }
        XCTAssertTrue(again)
    }

    func testReadAgainCountsOnlyTheNewReading() async {
        let clock = FakeClock(permits: ReaderSessionTests.unlimited)
        let sink = RecordingSink()
        let session = makeSession(body: "one two three", clock: clock, sink: sink, priorReadSeconds: 40)
        session.play()
        let finished = await waitUntil { session.state == .completed }
        XCTAssertTrue(finished)
        XCTAssertEqual(session.elapsedReadSeconds, 41.0, accuracy: 1e-6)

        session.restart()
        XCTAssertEqual(session.elapsedReadSeconds, 0)
        session.play()
        let again = await waitUntil { session.state == .completed }
        XCTAssertTrue(again)
        XCTAssertEqual(session.elapsedReadSeconds, 1.0, accuracy: 1e-6)
        XCTAssertEqual(sink.saved.last?.accumulatedReadSeconds ?? -1, 1.0, accuracy: 1e-6)
    }

    func testTogglePlaySwitchesBetweenPlayingAndPaused() {
        let clock = FakeClock(permits: 0)
        let session = makeSession(body: numberedBody(4), clock: clock, sink: nil)
        session.togglePlay()
        XCTAssertEqual(session.state, .playing)
        session.togglePlay()
        XCTAssertEqual(session.state, .paused)
    }
}
