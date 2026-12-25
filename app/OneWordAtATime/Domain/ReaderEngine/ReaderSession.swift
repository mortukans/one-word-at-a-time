// ReaderSession.swift — drives ReaderCore on the main actor for the UI.
//
// One scheduling Task at a time. The task sleeps until the core's deadline (monotonic clock),
// ticks the core once, republishes, and repeats. It holds `self` weakly and is cancelled on
// pause, suspend, restart and completion, so no playback continues after the reader goes away.

import Foundation
import Observation

protocol ReaderProgressSink: AnyObject {
    @MainActor func saveProgress(_ progress: ReadingProgress)
}

@MainActor
@Observable
final class ReaderSession {
    let content: ReadableContent

    /// The visible group.
    private(set) var words: [String]
    private(set) var state: ReaderState
    private(set) var progress: Double
    private(set) var completedWords: Int
    private(set) var tokenCount: Int
    private(set) var wpm: Int
    private(set) var groupSize: Int
    /// First token index of the visible group (for the hold-to-peek passage).
    private(set) var headIndex: Int
    /// Time spent playing since the first word, including `priorReadSeconds`. Zero after `restart`.
    private(set) var elapsedReadSeconds: Double

    @ObservationIgnored private var core: ReaderCore
    /// Held weakly: the sink must be kept alive by its owner.
    @ObservationIgnored private weak var sink: ReaderProgressSink?
    @ObservationIgnored private var loop: Task<Void, Never>?
    /// Clock value at which read time was last accrued; nil while not playing.
    @ObservationIgnored private var playMark: Double?
    @ObservationIgnored private var advancesSinceSave: Int

    private let clock: () -> Double
    private let sleeper: @Sendable (Double) async -> Void

    /// Progress is saved automatically after this many group advances.
    static let advancesPerAutoSave: Int = 8

    init(content: ReadableContent,
         startIndex: Int,
         wpm: Int,
         groupSize: Int,
         punctuationPauses: Bool,
         priorReadSeconds: Double = 0,
         sink: ReaderProgressSink?,
         clock: @escaping () -> Double = { ProcessInfo.processInfo.systemUptime },
         sleeper: (@Sendable (Double) async -> Void)? = nil) {
        let tokens: [ReaderToken] = Tokenizer.tokenize(content.body)
        let initialCore: ReaderCore = ReaderCore(tokens: tokens,
                                                 startIndex: startIndex,
                                                 wpm: wpm,
                                                 groupSize: groupSize,
                                                 punctuationPauses: punctuationPauses)
        let fallbackSleeper: @Sendable (Double) async -> Void = { seconds in
            let clamped: Double = max(0, seconds)
            try? await Task.sleep(nanoseconds: UInt64(clamped * 1_000_000_000))
        }

        self.content = content
        self.words = initialCore.currentWords
        self.state = initialCore.state
        self.progress = initialCore.progress
        self.completedWords = initialCore.completedWords
        self.tokenCount = initialCore.tokenCount
        self.wpm = initialCore.wpm
        self.groupSize = initialCore.groupSize
        self.headIndex = initialCore.groupStart
        self.elapsedReadSeconds = max(0, priorReadSeconds)
        self.core = initialCore
        self.sink = sink
        self.loop = nil
        self.playMark = nil
        self.advancesSinceSave = 0
        self.clock = clock
        self.sleeper = sleeper ?? fallbackSleeper
    }

    var isEmpty: Bool {
        return tokenCount == 0
    }

    // MARK: Transport

    func play() {
        guard core.state == .paused else { return }
        let now: Double = clock()
        core.play(now: now)
        guard core.state == .playing else { return }
        playMark = now
        publish()
        startLoop()
    }

    func pause() {
        guard core.state == .playing else { return }
        let now: Double = clock()
        core.pause(now: now)
        accrueReadTime(now: now)
        playMark = nil
        cancelLoop()
        publish()
        persist()
    }

    /// Playing → pause, paused → play. Does nothing when completed or empty (use `restart`).
    func togglePlay() {
        switch core.state {
        case .playing:
            pause()
        case .paused:
            play()
        case .idle, .completed:
            break
        }
    }

    // MARK: Settings

    func setWPM(_ v: Int) {
        core.setWPM(v, now: clock())
        publish()
        rescheduleIfPlaying()
    }

    func stepWPM(by steps: Int) {
        setWPM(core.wpm + steps * ReaderLimits.wpmStep)
    }

    func setGroupSize(_ v: Int) {
        core.setGroupSize(v)
        publish()
    }

    func stepGroupSize(by delta: Int) {
        setGroupSize(core.groupSize + delta)
    }

    func setPunctuationPauses(_ on: Bool) {
        core.setPunctuationPauses(on, now: clock())
        publish()
        rescheduleIfPlaying()
    }

    // MARK: Navigation

    func skipBack() {
        core.skipBack(now: clock())
        publish()
        rescheduleIfPlaying()
    }

    func skipForward() {
        core.skipForward(now: clock())
        publish()
        rescheduleIfPlaying()
    }

    /// Back to the first word, paused. The read time starts over too, so "Read in 3 min" on the
    /// completion screen is about this reading and not the sum of every earlier one.
    func restart() {
        playMark = nil
        elapsedReadSeconds = 0
        cancelLoop()
        core.restart()
        advancesSinceSave = 0
        publish()
    }

    // MARK: Lifecycle and persistence

    /// Pause (if playing) and persist. Call on background, on leaving the reader, on scene phase change.
    func suspend() {
        if core.state == .playing {
            pause()
        } else {
            cancelLoop()
            persist()
        }
    }

    /// Sends the current cursor to the sink. Does nothing for empty content.
    func persist() {
        advancesSinceSave = 0
        guard core.tokenCount > 0 else { return }
        guard let target = sink else { return }
        let record: ReadingProgress = ReadingProgress(contentKey: content.key,
                                                      contentRevision: content.revision,
                                                      resumeWordIndex: core.resumeIndex,
                                                      tokenCountAtSave: core.tokenCount,
                                                      isCompleted: core.state == .completed,
                                                      lastReadAt: Date(),
                                                      accumulatedReadSeconds: elapsedReadSeconds)
        target.saveProgress(record)
    }

    // MARK: Private

    private func startLoop() {
        loop?.cancel()
        let sleepFor: @Sendable (Double) async -> Void = sleeper
        loop = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let delay = self?.nextDelay() else { return }
                await sleepFor(delay)
                if Task.isCancelled { return }
                guard let session = self else { return }
                let keepGoing: Bool = session.handleTick()
                if !keepGoing { return }
            }
        }
    }

    private func cancelLoop() {
        loop?.cancel()
        loop = nil
    }

    private func rescheduleIfPlaying() {
        if core.state == .playing {
            startLoop()
        } else {
            cancelLoop()
        }
    }

    /// Seconds until the core's deadline; nil when not playing.
    private func nextDelay() -> Double? {
        guard let deadline = core.deadline() else { return nil }
        return max(0, deadline - clock())
    }

    /// Ticks the core once. Returns false when the loop should stop.
    private func handleTick() -> Bool {
        guard core.state == .playing else { return false }
        let now: Double = clock()
        let changed: Bool = core.tick(now: now)
        guard changed else { return true }

        accrueReadTime(now: now)
        if core.state == .completed {
            playMark = nil
            loop = nil
            publish()
            persist()
            return false
        }
        publish()
        advancesSinceSave += 1
        if advancesSinceSave >= ReaderSession.advancesPerAutoSave {
            persist()
        }
        return true
    }

    private func accrueReadTime(now: Double) {
        guard let mark = playMark else { return }
        let delta: Double = now - mark
        if delta > 0 {
            elapsedReadSeconds += delta
        }
        playMark = now
    }

    /// Copies the core's values to the observed properties, touching only those that changed.
    private func publish() {
        let newWords: [String] = core.currentWords
        if words != newWords { words = newWords }
        if state != core.state { state = core.state }
        let newProgress: Double = core.progress
        if progress != newProgress { progress = newProgress }
        if completedWords != core.completedWords { completedWords = core.completedWords }
        if tokenCount != core.tokenCount { tokenCount = core.tokenCount }
        if wpm != core.wpm { wpm = core.wpm }
        if groupSize != core.groupSize { groupSize = core.groupSize }
        if headIndex != core.groupStart { headIndex = core.groupStart }
    }

    // MARK: Peek

    /// The sentence(s) around the visible group, for the hold-to-peek overlay.
    func peekPassage(maxWords: Int = 32) -> PeekPassage {
        let length: Int = max(core.groupEnd - core.groupStart, 1)
        return ReaderPeek.passage(tokens: core.tokens,
                                  headIndex: core.groupStart,
                                  groupLength: length,
                                  maxWords: maxWords)
    }
}
