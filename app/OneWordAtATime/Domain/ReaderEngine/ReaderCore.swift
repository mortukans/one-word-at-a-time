// ReaderCore.swift — pure value-type playback state machine.
//
// Time is injected as `now` (seconds on any monotonic clock). There are no timers here.
//
// Semantics:
// - A group is tokens[groupStart..<groupEnd]. It is visible for its whole duration and counts as
//   "in progress" until that duration has elapsed; only then are its words "completed".
// - `.idle` is used only for an empty token list. A non-empty core starts `.paused` with its
//   first group visible.
// - Pausing freezes the remaining duration of the visible group; resuming continues it.
// - When the last group's duration elapses the state becomes `.completed`; the last group stays
//   visible (groupStart/groupEnd are unchanged) so the screen is never blank.

enum ReaderState: Equatable {
    case idle
    case paused
    case playing
    case completed
}

struct ReaderCore {
    private(set) var tokens: [ReaderToken]
    private(set) var wpm: Int
    /// Applies to the NEXT group (see `setGroupSize`).
    private(set) var groupSize: Int
    private(set) var punctuationPauses: Bool
    private(set) var state: ReaderState
    /// Index of the first token of the visible group.
    private(set) var groupStart: Int
    /// Exclusive end of the visible group; the next undisplayed token.
    private(set) var groupEnd: Int

    /// Full duration of the visible group at the current settings.
    private var groupDuration: Double
    /// Remaining duration of the visible group. Meaningful while not playing.
    private var pausedRemaining: Double
    /// Absolute end time of the visible group. Meaningful while playing.
    private var deadlineTime: Double

    /// A tick that arrives at most this late schedules the next group from the missed deadline,
    /// so ordinary timer jitter does not slow the effective WPM. A later tick (a stall) schedules
    /// from `now`, so text is never burst through.
    static let driftCarryTolerance: Double = 0.05

    init(tokens: [ReaderToken], startIndex: Int = 0, wpm: Int, groupSize: Int, punctuationPauses: Bool) {
        self.tokens = tokens
        self.wpm = ReaderLimits.clampWPM(wpm)
        self.groupSize = ReaderLimits.clampGroup(groupSize)
        self.punctuationPauses = punctuationPauses
        self.state = .idle
        self.groupStart = 0
        self.groupEnd = 0
        self.groupDuration = ReaderTiming.minimumGroupDuration
        self.pausedRemaining = ReaderTiming.minimumGroupDuration
        self.deadlineTime = 0
        if !tokens.isEmpty {
            place(at: startIndex)
        }
    }

    // MARK: Derived values

    var tokenCount: Int {
        return tokens.count
    }

    var currentGroup: ArraySlice<ReaderToken> {
        return tokens[groupStart..<groupEnd]
    }

    var currentWords: [String] {
        var result: [String] = []
        result.reserveCapacity(groupEnd - groupStart)
        for token in tokens[groupStart..<groupEnd] {
            result.append(token.text)
        }
        return result
    }

    /// Tokens whose display time has fully elapsed.
    var completedWords: Int {
        switch state {
        case .completed:
            return tokens.count
        case .idle, .paused, .playing:
            return groupStart
        }
    }

    var progress: Double {
        if tokens.isEmpty { return 0 }
        return Double(completedWords) / Double(tokens.count)
    }

    /// The cursor to persist: the start of the visible group, or `tokenCount` once completed.
    var resumeIndex: Int {
        switch state {
        case .completed:
            return tokens.count
        case .idle, .paused, .playing:
            return groupStart
        }
    }

    var isLastGroup: Bool {
        return groupEnd >= tokens.count
    }

    /// Time at which the current group ends while playing; nil otherwise.
    func deadline() -> Double? {
        switch state {
        case .playing:
            return deadlineTime
        case .idle, .paused, .completed:
            return nil
        }
    }

    /// Remaining display time of the visible group (0 when completed or empty).
    func remainingTime(now: Double) -> Double {
        switch state {
        case .playing:
            return min(max(deadlineTime - now, 0), groupDuration)
        case .paused:
            return pausedRemaining
        case .idle, .completed:
            return 0
        }
    }

    // MARK: Transport

    mutating func play(now: Double) {
        guard state == .paused, !tokens.isEmpty else { return }
        deadlineTime = now + pausedRemaining
        state = .playing
    }

    mutating func pause(now: Double) {
        guard state == .playing else { return }
        pausedRemaining = min(max(deadlineTime - now, 0), groupDuration)
        state = .paused
    }

    /// Advance if `now >= deadline`. Returns true if the visible group changed or the state became
    /// `.completed`. Advances at most ONE group per call.
    @discardableResult
    mutating func tick(now: Double) -> Bool {
        guard state == .playing else { return false }
        guard now >= deadlineTime else { return false }

        if groupEnd >= tokens.count {
            pausedRemaining = 0
            state = .completed
            return true
        }

        let lateness: Double = now - deadlineTime
        let base: Double = lateness <= ReaderCore.driftCarryTolerance ? deadlineTime : now
        formGroup(at: groupEnd)
        deadlineTime = base + groupDuration
        return true
    }

    // MARK: Settings

    mutating func setWPM(_ value: Int, now: Double) {
        let clamped: Int = ReaderLimits.clampWPM(value)
        guard clamped != wpm else { return }
        let fraction: Double = remainingFraction(now: now)
        wpm = clamped
        applyNewDuration(remainingFraction: fraction, now: now)
    }

    /// Takes effect from the next group. Exception: while paused on a group that has not started
    /// playing, the visible group is re-formed so the paused preview matches the new size.
    mutating func setGroupSize(_ value: Int) {
        let clamped: Int = ReaderLimits.clampGroup(value)
        guard clamped != groupSize else { return }
        groupSize = clamped
        guard !tokens.isEmpty else { return }
        if state == .paused && pausedRemaining >= groupDuration {
            formGroup(at: groupStart)
        }
    }

    mutating func setPunctuationPauses(_ on: Bool, now: Double) {
        guard on != punctuationPauses else { return }
        let fraction: Double = remainingFraction(now: now)
        punctuationPauses = on
        applyNewDuration(remainingFraction: fraction, now: now)
    }

    // MARK: Navigation

    /// Moves back by `groupSize` tokens (not below 0) and restarts that group's duration.
    /// From completed: shows the last group, paused.
    mutating func skipBack(now: Double) {
        guard !tokens.isEmpty else { return }
        switch state {
        case .completed:
            place(at: tokens.count)
        case .paused, .idle:
            formGroup(at: max(0, groupStart - groupSize))
        case .playing:
            formGroup(at: max(0, groupStart - groupSize))
            deadlineTime = now + groupDuration
        }
    }

    /// Moves to the group after the visible one. On the last group (or when completed) it does
    /// nothing; it never completes the text.
    mutating func skipForward(now: Double) {
        guard !tokens.isEmpty else { return }
        guard groupEnd < tokens.count else { return }
        switch state {
        case .completed:
            return
        case .paused, .idle:
            formGroup(at: groupEnd)
        case .playing:
            formGroup(at: groupEnd)
            deadlineTime = now + groupDuration
        }
    }

    mutating func restart() {
        guard !tokens.isEmpty else { return }
        place(at: 0)
    }

    mutating func seek(to index: Int) {
        guard !tokens.isEmpty else { return }
        place(at: index)
    }

    // MARK: Private

    /// Shows the group starting at `index`, paused with its full duration remaining.
    /// An index at or past the end shows the last group. Requires a non-empty token list.
    private mutating func place(at index: Int) {
        let count: Int = tokens.count
        let clamped: Int = min(max(index, 0), count)
        let start: Int = clamped >= count ? max(0, count - groupSize) : clamped
        formGroup(at: start)
        state = .paused
    }

    /// Re-forms the visible group at `start` using the current group size and resets its elapsed
    /// time. Does not change `state` or `deadlineTime`.
    private mutating func formGroup(at start: Int) {
        let count: Int = tokens.count
        let safeStart: Int = min(max(start, 0), count)
        groupStart = safeStart
        groupEnd = min(safeStart + groupSize, count)
        groupDuration = computeDuration()
        pausedRemaining = groupDuration
    }

    private func computeDuration() -> Double {
        return ReaderTiming.duration(for: tokens[groupStart..<groupEnd],
                                     wpm: wpm,
                                     punctuationPauses: punctuationPauses,
                                     isLastGroup: groupEnd >= tokens.count)
    }

    /// 1 when the group has not started, 0 when its time is up.
    private func remainingFraction(now: Double) -> Double {
        guard groupDuration > 0 else { return 0 }
        let fraction: Double = remainingTime(now: now) / groupDuration
        return min(max(fraction, 0), 1)
    }

    private mutating func applyNewDuration(remainingFraction fraction: Double, now: Double) {
        guard !tokens.isEmpty else { return }
        groupDuration = computeDuration()
        let newRemaining: Double = fraction * groupDuration
        switch state {
        case .playing:
            deadlineTime = now + newRemaining
        case .paused:
            pausedRemaining = newRemaining
        case .idle, .completed:
            pausedRemaining = 0
        }
    }
}
