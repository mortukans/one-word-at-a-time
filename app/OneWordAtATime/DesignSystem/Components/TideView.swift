// TideView.swift — progress as water (spec §1, §6).
//
//   TideView(progress: engine.progress, wpm: prefs.wpm, isAnimating: engine.isPlaying)   // reader background
//   TideCapsule(progress: 0.42)                                                           // library cards
//   TideProgressLine(progress: 0.42)                                                      // the 4 pt line
//
// All three are decorative and hidden from accessibility: always put a number or label next to them.

import SwiftUI

// MARK: - Full-bleed tide

/// Full-bleed water behind the reader. The surface sits at
/// `height × (0.92 − 0.50 × progress)` and rises with the `tideRise` spring
/// (it steps without a spring under Reduce Motion). The crest drifts at `wpm ÷ 250`,
/// clamped to 0.5–2.5, and stands still when `isAnimating` is false.
struct TideView: View {
    private let progress: Double
    private let wpm: Int
    private let isAnimating: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(progress: Double, wpm: Int, isAnimating: Bool) {
        self.progress = progress
        self.wpm = wpm
        self.isAnimating = isAnimating
    }

    /// Height of the wave band that forms the crest.
    static let crestHeight: CGFloat = 40

    /// Where the water surface sits, as a fraction of the height from the top:
    /// 0.92 at progress 0, 0.42 at progress 1. Progress is clamped to 0...1.
    nonisolated static func surfaceFraction(progress: Double) -> Double {
        let safe: Double = progress.isNaN ? 0 : progress
        let clamped: Double = min(max(safe, 0), 1)
        return 0.92 - 0.50 * clamped
    }

    /// Crest drift speed for a reading speed: `wpm ÷ 250`, clamped to 0.5...2.5.
    nonisolated static func waveSpeed(wpm: Int) -> Double {
        let raw: Double = Double(wpm) / 250.0
        return min(max(raw, 0.5), 2.5)
    }

    var body: some View {
        GeometryReader { proxy in
            TideWater(
                speed: TideView.waveSpeed(wpm: wpm),
                isAnimating: isAnimating
            )
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
            .offset(y: surfaceY(in: proxy.size.height))
            .animation(reduceMotion ? nil : TideMotion.tideRise, value: progress)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    /// Top of the water body. The crest's mid-line is what sits on the spec's surface line.
    private func surfaceY(in height: CGFloat) -> CGFloat {
        let fraction: CGFloat = CGFloat(TideView.surfaceFraction(progress: progress))
        return height * fraction - TideView.crestHeight * 0.5
    }
}

/// Crest band on top, solid water underneath (overlapping by a point so no seam can show).
private struct TideWater: View {
    let speed: Double
    let isAnimating: Bool

    @Environment(\.tide) private var tide

    var body: some View {
        ZStack(alignment: .top) {
            Rectangle()
                .fill(tide.water)
                .padding(.top, TideView.crestHeight - 1)
            WaveBand(height: TideView.crestHeight, speed: speed, isAnimating: isAnimating)
        }
    }
}

// MARK: - Capsule

/// The small vertical "tide capsule": a track that fills with water from the bottom.
struct TideCapsule: View {
    private let progress: Double
    private let width: CGFloat
    private let height: CGFloat

    @Environment(\.tide) private var tide

    init(progress: Double, width: CGFloat = 14, height: CGFloat = 56) {
        self.progress = progress
        self.width = width
        self.height = height
    }

    private var clamped: CGFloat {
        let safe: Double = progress.isNaN ? 0 : progress
        return CGFloat(min(max(safe, 0), 1))
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Rectangle()
                .fill(tide.surfaceElevated)
            Rectangle()
                .fill(tide.water)
                .frame(height: height * clamped)
        }
        .frame(width: width, height: height)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(tide.border, lineWidth: 1))
        .accessibilityHidden(true)
    }
}

// MARK: - 4 pt line

/// The 4 pt progress line: the only progress chrome while the reader is playing.
struct TideProgressLine: View {
    private let progress: Double

    @Environment(\.tide) private var tide

    init(progress: Double) {
        self.progress = progress
    }

    static let thickness: CGFloat = 4

    private var clamped: CGFloat {
        let safe: Double = progress.isNaN ? 0 : progress
        return CGFloat(min(max(safe, 0), 1))
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(tide.lineTrack)
                Capsule()
                    .fill(tide.line)
                    .frame(width: proxy.size.width * clamped)
            }
        }
        .frame(height: TideProgressLine.thickness)
        .accessibilityHidden(true)
    }
}
