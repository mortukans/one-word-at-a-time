// LottiePlayer.swift — the eight Lottie files and thin SwiftUI wrappers over lottie-ios 4.x.
//
// All wrappers are decorative: hidden from accessibility, never hit-testable, and they honour
// Reduce Motion. A file that fails to load renders as `Color.clear` — never a crash.
//
//   LoopingLottie(name: TideLottie.paperBoat.rawValue)
//   OneShotLottie(name: TideLottie.rippleTap.rawValue, trigger: tapCount)
//   ProgressLottie(name: TideLottie.playPause.rawValue, progress: isPlaying ? 1 : 0)

import SwiftUI
import UIKit
import Lottie

// MARK: - File names

/// The bundled animations (Resources/Lottie/<rawValue>.json).
enum TideLottie: String, CaseIterable {
    case splashDrop = "splash_drop"
    case waveLoop = "wave_loop"
    case playPause = "play_pause"
    case rippleTap = "ripple_tap"
    case swipeHint = "swipe_hint"
    case bookmarkSplash = "bookmark_splash"
    case paperBoat = "paper_boat"
    case tideComplete = "tide_complete"

    /// The file name without extension, as the wrappers expect it.
    var name: String {
        return rawValue
    }

    /// Loads (and caches, via Lottie's shared cache) an animation from the main bundle.
    static func animation(named name: String) -> LottieAnimation? {
        return LottieAnimation.named(name, bundle: Bundle.main)
    }
}

// MARK: - Looping

/// Loops forever. Under Reduce Motion it shows one still frame (`stillProgress`, default 0.5 —
/// a pleasant mid-frame for the wave and the boat).
struct LoopingLottie: View {
    private let name: String
    private let speed: Double
    private let tint: Color?
    private let stillProgress: Double
    private let contentMode: UIView.ContentMode

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// - Parameters:
    ///   - name: file name without extension, e.g. `TideLottie.waveLoop.rawValue`.
    ///   - speed: playback speed multiplier.
    ///   - tint: optional single colour applied to every fill and stroke (dark / sepia themes).
    ///   - stillProgress: the 0...1 frame shown under Reduce Motion.
    ///   - contentMode: `.scaleAspectFit` by default; use `.scaleToFill` to stretch a wave to any width.
    init(
        name: String,
        speed: Double = 1,
        tint: Color? = nil,
        stillProgress: Double = 0.5,
        contentMode: UIView.ContentMode = .scaleAspectFit
    ) {
        self.name = name
        self.speed = speed
        self.tint = tint
        self.stillProgress = stillProgress
        self.contentMode = contentMode
    }

    var body: some View {
        TideLottieCanvas(
            name: name,
            mode: playbackMode,
            speed: max(speed, 0.01),
            tint: tint,
            contentMode: contentMode
        )
    }

    private var playbackMode: LottiePlaybackMode {
        if reduceMotion {
            let still: AnimationProgressTime = AnimationProgressTime(TideLottieMath.clamp01(stillProgress))
            return LottiePlaybackMode.paused(at: .progress(still))
        }
        return LottiePlaybackMode.playing(.fromProgress(0, toProgress: 1, loopMode: .loop))
    }
}

// MARK: - One shot

/// Plays once from the start every time `trigger` changes, and on appear when `trigger > 0`.
/// While `trigger <= 0` nothing is drawn. Under Reduce Motion it jumps to the last frame.
///
/// `loopTailFrom` (0...1) keeps the tail looping after the first pass — for `tide_complete`,
/// which plays frames 0–120 once and then loops 120–180: `loopTailFrom: 120.0 / 180.0`.
struct OneShotLottie: View {
    private let name: String
    private let trigger: Int
    private let loopTailFrom: Double?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isLoopingTail: Bool = false

    init(name: String, trigger: Int, loopTailFrom: Double? = nil) {
        self.name = name
        self.trigger = trigger
        self.loopTailFrom = loopTailFrom
    }

    var body: some View {
        Group {
            if trigger > 0 {
                player
            } else {
                Color.clear
                    .accessibilityHidden(true)
            }
        }
        .task(id: trigger) {
            await switchToTailWhenFirstPassEnds()
        }
    }

    private var player: some View {
        // A new identity per trigger makes Lottie start again from the first frame.
        TideLottieCanvas(
            name: name,
            mode: playbackMode,
            speed: 1,
            tint: nil,
            contentMode: .scaleAspectFit
        )
        .id(trigger)
    }

    private var playbackMode: LottiePlaybackMode {
        if reduceMotion {
            return LottiePlaybackMode.paused(at: .progress(1))
        }
        if isLoopingTail, let tail: Double = loopTailFrom {
            let from: AnimationProgressTime = AnimationProgressTime(TideLottieMath.clamp01(tail))
            return LottiePlaybackMode.playing(.fromProgress(from, toProgress: 1, loopMode: .loop))
        }
        if let tail: Double = loopTailFrom {
            let to: AnimationProgressTime = AnimationProgressTime(TideLottieMath.clamp01(tail))
            return LottiePlaybackMode.playing(.fromProgress(0, toProgress: to, loopMode: .playOnce))
        }
        return LottiePlaybackMode.playing(.fromProgress(0, toProgress: 1, loopMode: .playOnce))
    }

    private func switchToTailWhenFirstPassEnds() async {
        isLoopingTail = false
        guard trigger > 0, !reduceMotion, let tail: Double = loopTailFrom else { return }
        guard let animation: LottieAnimation = TideLottie.animation(named: name) else { return }
        let seconds: Double = Double(animation.duration) * TideLottieMath.clamp01(tail)
        let nanoseconds: UInt64 = UInt64(max(seconds, 0) * 1_000_000_000)
        do {
            try await Task.sleep(nanoseconds: nanoseconds)
        } catch {
            return
        }
        isLoopingTail = true
    }
}

// MARK: - Progress driven

/// Shows a fixed normalised progress (0...1) and animates to it when it changes.
/// `play_pause`: 0 = play glyph, 1 = pause glyph. `bookmark_splash`: 0 = off, 1 = on.
struct ProgressLottie: View {
    private let name: String
    private let progress: Double
    private let duration: Double
    private let animatesBackward: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Double

    /// - Parameters:
    ///   - duration: seconds for a full 0→1 change (0.3 suits `play_pause`, 0.6 `bookmark_splash`).
    ///   - animatesBackward: `false` snaps straight back when progress decreases
    ///     (the bookmark: splash on save, plain outline on unsave).
    init(name: String, progress: Double, duration: Double = 0.3, animatesBackward: Bool = true) {
        self.name = name
        self.progress = progress
        self.duration = duration
        self.animatesBackward = animatesBackward
        self._shown = State(initialValue: TideLottieMath.clamp01(progress))
    }

    var body: some View {
        ProgressLottieFrame(name: name, progress: shown)
            .onChange(of: progress) { oldValue, newValue in
                move(from: oldValue, to: newValue)
            }
    }

    private func move(from oldValue: Double, to newValue: Double) {
        let target: Double = TideLottieMath.clamp01(newValue)
        let goingBack: Bool = newValue < oldValue
        if reduceMotion || (goingBack && !animatesBackward) || duration <= 0 {
            var transaction: Transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                shown = target
            }
        } else {
            withAnimation(Animation.linear(duration: duration)) {
                shown = target
            }
        }
    }
}

/// Animatable, so SwiftUI feeds it every in-between progress value while `shown` animates.
private struct ProgressLottieFrame: View, Animatable {
    let name: String
    var progress: Double

    var animatableData: Double {
        get { return progress }
        set { progress = newValue }
    }

    var body: some View {
        TideLottieCanvas(
            name: name,
            mode: LottiePlaybackMode.paused(at: .progress(AnimationProgressTime(TideLottieMath.clamp01(progress)))),
            speed: 1,
            tint: nil,
            contentMode: .scaleAspectFit
        )
    }
}

// MARK: - Shared canvas

/// The one place that touches `LottieView`.
private struct TideLottieCanvas: View {
    let name: String
    let mode: LottiePlaybackMode
    let speed: Double
    let tint: Color?
    let contentMode: UIView.ContentMode

    var body: some View {
        Group {
            if let animation: LottieAnimation = TideLottie.animation(named: name) {
                lottie(animation)
            } else {
                Color.clear
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    @MainActor
    private func lottie(_ animation: LottieAnimation) -> some View {
        let uiTint: UIColor? = tint.map { (color: Color) -> UIColor in
            return UIColor(color)
        }
        let fit: UIView.ContentMode = contentMode
        let playback: LottiePlaybackMode = mode
        return LottieView(animation: animation)
            .resizable()
            .playbackMode(playback)
            .animationSpeed(speed)
            .configure { (view: LottieAnimationView) -> Void in
                view.contentMode = fit
                LottieTint.recolor(view, fill: uiTint, stroke: uiTint)
            }
    }
}

// MARK: - Recolouring

/// Runtime recolouring for the dark and sepia themes (spec §7). The exported files name their
/// shape items "Fill" / "Stroke"; "Fill 1" / "Stroke 1" (After Effects' default names) are covered
/// too. Keypaths that match nothing are simply ignored by Lottie.
@MainActor
enum LottieTint {
    static let fillKeypaths: [String] = ["**.Fill.Color", "**.Fill 1.Color"]
    static let strokeKeypaths: [String] = ["**.Stroke.Color", "**.Stroke 1.Color"]

    /// Remembers what was last applied to each view, so repeated SwiftUI updates do not make
    /// Lottie rebuild its layers for an unchanged colour.
    private static let applied: NSMapTable<LottieAnimationView, NSString> = NSMapTable<LottieAnimationView, NSString>.weakToStrongObjects()

    /// Replaces every fill and/or stroke colour in `view`. Passing `nil` leaves that part alone.
    static func recolor(_ view: LottieAnimationView, fill: UIColor?, stroke: UIColor?) {
        if fill == nil && stroke == nil {
            return
        }
        let signature: NSString = NSString(string: describe(fill) + "|" + describe(stroke))
        if let previous: NSString = applied.object(forKey: view), previous == signature {
            return
        }
        applied.setObject(signature, forKey: view)

        if let fill: UIColor = fill {
            let provider: ColorValueProvider = ColorValueProvider(lottieColor(fill))
            for keypath: String in fillKeypaths {
                view.setValueProvider(provider, keypath: AnimationKeypath(keypath: keypath))
            }
        }
        if let stroke: UIColor = stroke {
            let provider: ColorValueProvider = ColorValueProvider(lottieColor(stroke))
            for keypath: String in strokeKeypaths {
                view.setValueProvider(provider, keypath: AnimationKeypath(keypath: keypath))
            }
        }
    }

    static func lottieColor(_ color: UIColor) -> LottieColor {
        let parts: [CGFloat] = rgba(color)
        return LottieColor(r: Double(parts[0]), g: Double(parts[1]), b: Double(parts[2]), a: Double(parts[3]))
    }

    private static func rgba(_ color: UIColor) -> [CGFloat] {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 1
        if color.getRed(&red, green: &green, blue: &blue, alpha: &alpha) {
            return [red, green, blue, alpha]
        }
        var white: CGFloat = 0
        if color.getWhite(&white, alpha: &alpha) {
            return [white, white, white, alpha]
        }
        return [0, 0, 0, 1]
    }

    private static func describe(_ color: UIColor?) -> String {
        guard let color: UIColor = color else { return "-" }
        let parts: [CGFloat] = rgba(color)
        return String(format: "%.4f,%.4f,%.4f,%.4f", Double(parts[0]), Double(parts[1]), Double(parts[2]), Double(parts[3]))
    }
}

enum TideLottieMath {
    static func clamp01(_ value: Double) -> Double {
        if value.isNaN {
            return 0
        }
        return min(max(value, 0), 1)
    }
}
