// ReaderGestureLayer.swift — the invisible layer under the controls that takes taps and drags.
//
// One DragGesture with no minimum distance does both jobs: a touch that never travels 12 pt is a
// tap (play / pause, with a ripple at the touch point); anything longer is interpreted by
// `ReaderDragInterpreter`. The layer is also the reader's single accessibility element for the
// word: a button that reads the visible words.

import SwiftUI

struct ReaderGestureLayer: View {
    let swipeLeftIsFaster: Bool
    /// The visible words joined by spaces (the accessibility label).
    let spokenWords: String
    let isPlaying: Bool
    let onTap: () -> Void
    let onAxisLocked: (ReaderDragAxis) -> Void
    let onSteps: (ReaderDragSteps) -> Void
    /// Called when a drag that had locked an axis ends or is cancelled.
    let onDragEnded: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var interpreter: ReaderDragInterpreter = ReaderDragInterpreter()
    @State private var rippleTrigger: Int = 0
    @State private var ripplePoint: CGPoint = CGPoint.zero
    @GestureState private var isTouching: Bool = false

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .gesture(dragGesture)
            .overlay {
                ReaderRippleView(trigger: rippleTrigger, point: ripplePoint)
            }
            .onChange(of: isTouching) { _, touching in
                if !touching {
                    finishIfCancelled()
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: spokenWords))
            .accessibilityValue(Text(verbatim: isPlaying ? "Playing" : "Paused"))
            .accessibilityHint(Text(verbatim: "Double tap to play or pause"))
            .accessibilityAddTraits(AccessibilityTraits.isButton)
            .accessibilityAction {
                onTap()
            }
            .accessibilityIdentifier("reader.word")
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isTouching) { (_: DragGesture.Value, state: inout Bool, _: inout Transaction) in
                state = true
            }
            .onChanged { (value: DragGesture.Value) in
                handleChanged(value)
            }
            .onEnded { (value: DragGesture.Value) in
                handleEnded(value)
            }
    }

    private func handleChanged(_ value: DragGesture.Value) {
        var working: ReaderDragInterpreter = interpreter
        if !working.isActive {
            working.begin(startX: value.startLocation.x, swipeLeftIsFaster: swipeLeftIsFaster)
        }
        let axisBefore: ReaderDragAxis = working.axis
        let steps: ReaderDragSteps = working.update(translation: value.translation)
        let axisAfter: ReaderDragAxis = working.axis
        interpreter = working

        if axisBefore != axisAfter {
            onAxisLocked(axisAfter)
        }
        if !steps.isEmpty {
            onSteps(steps)
        }
    }

    private func handleEnded(_ value: DragGesture.Value) {
        var working: ReaderDragInterpreter = interpreter
        if !working.isActive {
            working.begin(startX: value.startLocation.x, swipeLeftIsFaster: swipeLeftIsFaster)
        }
        let axisBefore: ReaderDragAxis = working.axis
        let steps: ReaderDragSteps = working.update(translation: value.translation)
        let axisAfter: ReaderDragAxis = working.axis
        let wasTap: Bool = working.isTap
        working.end()
        interpreter = working

        if axisBefore != axisAfter {
            onAxisLocked(axisAfter)
        }
        if !steps.isEmpty {
            onSteps(steps)
        }
        if wasTap {
            if !reduceMotion {
                ripplePoint = value.location
                rippleTrigger += 1
            }
            onTap()
        } else if axisAfter != ReaderDragAxis.undecided {
            onDragEnded()
        }
    }

    /// The system can take a touch away without calling `onEnded` (an alert, a system gesture).
    /// The gesture state resets either way, so clean up here if the interpreter is still active.
    private func finishIfCancelled() {
        var working: ReaderDragInterpreter = interpreter
        guard working.isActive else { return }
        let axis: ReaderDragAxis = working.axis
        working.end()
        interpreter = working
        if axis != ReaderDragAxis.undecided {
            onDragEnded()
        }
    }
}

// MARK: - Ripple

/// `ripple_tap` played once at the touch point, then removed.
struct ReaderRippleView: View {
    let trigger: Int
    let point: CGPoint

    static let size: CGFloat = 140

    @State private var visibleTrigger: Int = 0

    var body: some View {
        ZStack {
            Color.clear
            if trigger > 0 && visibleTrigger == trigger {
                OneShotLottie(name: TideLottie.rippleTap.rawValue, trigger: trigger)
                    .frame(width: ReaderRippleView.size, height: ReaderRippleView.size)
                    .position(x: point.x, y: point.y)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: trigger) {
            await showThenRemove()
        }
    }

    private func showThenRemove() async {
        guard trigger > 0 else { return }
        visibleTrigger = trigger
        do {
            try await Task.sleep(nanoseconds: 800_000_000)
        } catch {
            return
        }
        if Task.isCancelled { return }
        visibleTrigger = 0
    }
}
