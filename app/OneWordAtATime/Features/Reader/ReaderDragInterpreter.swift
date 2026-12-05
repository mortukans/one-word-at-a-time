// ReaderDragInterpreter.swift — turns a drag in the reader into speed steps and word steps.
//
// Pure value type: no SwiftUI, no haptics, no session. The gesture view feeds it translations and
// applies whatever steps come back (spec §6):
//   - a drag that starts within 24 pt of the left edge is ignored (system back gesture);
//   - the axis is decided once, after 12 pt of travel, and stays locked for the gesture;
//   - horizontal: every 28 pt = one 25-WPM step; vertical: every 44 pt = one word;
//   - steps are counted from the total travel, so slow drags made of tiny deltas still step and
//     dragging back undoes steps.

import CoreGraphics

enum ReaderDragAxis: Equatable {
    case undecided
    case horizontal
    case vertical
}

/// What one drag update asks for. Positive `wpmSteps` = faster, positive `wordSteps` = more words.
struct ReaderDragSteps: Equatable {
    var wpmSteps: Int
    var wordSteps: Int

    static let none: ReaderDragSteps = ReaderDragSteps(wpmSteps: 0, wordSteps: 0)

    var isEmpty: Bool {
        return wpmSteps == 0 && wordSteps == 0
    }
}

struct ReaderDragInterpreter {
    /// Drags starting closer than this to the left edge are left to the system.
    static let leftEdgeExclusion: CGFloat = 24
    /// Travel after which the dominant axis is locked (and the touch is no longer a tap).
    static let axisLockDistance: CGFloat = 12
    static let pointsPerWPMStep: CGFloat = 28
    static let pointsPerWordStep: CGFloat = 44

    /// True between `begin` and `end`.
    private(set) var isActive: Bool = false
    /// True when the drag started in the left-edge zone: it never produces steps.
    private(set) var isIgnored: Bool = false
    private(set) var axis: ReaderDragAxis = ReaderDragAxis.undecided
    /// Total translation since `begin`.
    private(set) var translation: CGSize = CGSize.zero

    private var swipeLeftIsFaster: Bool = true
    private var hasLeftTapSlop: Bool = false
    /// Whole steps of raw travel already reported (signed like the translation).
    private var reportedHorizontal: Int = 0
    private var reportedVertical: Int = 0

    init() {}

    /// A touch that never travelled 12 pt: treat it as a tap when it ends.
    var isTap: Bool {
        return isActive && !hasLeftTapSlop
    }

    /// Starts a gesture. `startX` is the touch-down x in the reader's coordinate space.
    mutating func begin(startX: CGFloat, swipeLeftIsFaster: Bool) {
        isActive = true
        isIgnored = startX < ReaderDragInterpreter.leftEdgeExclusion
        axis = ReaderDragAxis.undecided
        translation = CGSize.zero
        self.swipeLeftIsFaster = swipeLeftIsFaster
        hasLeftTapSlop = false
        reportedHorizontal = 0
        reportedVertical = 0
    }

    /// Feeds the TOTAL translation since the gesture began (what `DragGesture.Value.translation`
    /// reports). Returns the steps newly earned since the previous call.
    mutating func update(translation newTranslation: CGSize) -> ReaderDragSteps {
        guard isActive else { return ReaderDragSteps.none }
        translation = newTranslation

        let width: CGFloat = newTranslation.width
        let height: CGFloat = newTranslation.height
        let distance: CGFloat = (width * width + height * height).squareRoot()
        if distance >= ReaderDragInterpreter.axisLockDistance {
            hasLeftTapSlop = true
        }
        if isIgnored {
            return ReaderDragSteps.none
        }

        if axis == ReaderDragAxis.undecided {
            guard distance >= ReaderDragInterpreter.axisLockDistance else {
                return ReaderDragSteps.none
            }
            axis = abs(width) >= abs(height) ? ReaderDragAxis.horizontal : ReaderDragAxis.vertical
        }

        switch axis {
        case .undecided:
            return ReaderDragSteps.none
        case .horizontal:
            let total: Int = ReaderDragInterpreter.wholeSteps(width, per: ReaderDragInterpreter.pointsPerWPMStep)
            let delta: Int = total - reportedHorizontal
            reportedHorizontal = total
            if delta == 0 {
                return ReaderDragSteps.none
            }
            // Raw travel is negative to the left. Left = faster unless the preference flips it.
            let wpmSteps: Int = swipeLeftIsFaster ? -delta : delta
            return ReaderDragSteps(wpmSteps: wpmSteps, wordSteps: 0)
        case .vertical:
            let total: Int = ReaderDragInterpreter.wholeSteps(height, per: ReaderDragInterpreter.pointsPerWordStep)
            let delta: Int = total - reportedVertical
            reportedVertical = total
            if delta == 0 {
                return ReaderDragSteps.none
            }
            // Raw travel is negative upwards. Up = more words.
            return ReaderDragSteps(wpmSteps: 0, wordSteps: -delta)
        }
    }

    /// Feeds an incremental movement; the remainder below one step is kept for the next call.
    mutating func move(by delta: CGSize) -> ReaderDragSteps {
        let next: CGSize = CGSize(width: translation.width + delta.width,
                                  height: translation.height + delta.height)
        return update(translation: next)
    }

    /// Ends (or cancels) the gesture and clears every counter.
    mutating func end() {
        isActive = false
        isIgnored = false
        axis = ReaderDragAxis.undecided
        translation = CGSize.zero
        hasLeftTapSlop = false
        reportedHorizontal = 0
        reportedVertical = 0
    }

    /// Whole steps in `travel`, rounded towards zero (27.9 pt of a 28 pt step is still 0).
    static func wholeSteps(_ travel: CGFloat, per pointsPerStep: CGFloat) -> Int {
        guard pointsPerStep > 0, travel.isFinite else { return 0 }
        let raw: CGFloat = (travel / pointsPerStep).rounded(FloatingPointRoundingRule.towardZero)
        return Int(raw)
    }
}
