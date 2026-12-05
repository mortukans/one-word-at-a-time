// WaveViews.swift — water drawn in pure SwiftUI (no Lottie), for places where a wave must stretch
// to any width and take its colours from the palette.
//
//   WaveBand(height: 40)                       // drifting surface, palette colours
//   WaveBand(height: 60, speed: 0.6, front: tide.waterDeep, back: nil)   // hero card
//   header.overlay(alignment: .bottom) { WaveEdge() }                    // static edge

import SwiftUI

// MARK: - Shape

/// A sine wave line, filled from the line down to the bottom of the rect.
/// The line's mid-height sits `amplitude` below the top of the rect, so crests touch the top edge.
struct WaveShape: Shape {
    /// Radians. Increasing phase moves the wave to the left.
    var phase: Double
    var amplitude: CGFloat
    var wavelength: CGFloat

    init(phase: Double, amplitude: CGFloat, wavelength: CGFloat) {
        self.phase = phase
        self.amplitude = amplitude
        self.wavelength = wavelength
    }

    var animatableData: Double {
        get { return phase }
        set { phase = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path: Path = Path()
        guard rect.width > 0, rect.height > 0 else { return path }

        let safeWavelength: CGFloat = max(wavelength, 1)
        let midY: CGFloat = rect.minY + amplitude
        let step: CGFloat = 4
        let twoPi: Double = Double.pi * 2

        var x: CGFloat = rect.minX
        var isFirst: Bool = true
        while x < rect.maxX + step {
            let clampedX: CGFloat = min(x, rect.maxX)
            let relative: Double = Double((clampedX - rect.minX) / safeWavelength)
            let angle: Double = relative * twoPi + phase
            let y: CGFloat = midY + amplitude * CGFloat(sin(angle))
            let point: CGPoint = CGPoint(x: clampedX, y: y)
            if isFirst {
                path.move(to: point)
                isFirst = false
            } else {
                path.addLine(to: point)
            }
            x += step
        }

        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

// MARK: - Drifting band

/// Two layered waves drifting at different speeds: the front wave (`water`) over a lighter crest
/// wave (`waterCrest`) running the other way. `height` is the height of the whole band; everything
/// below the wave line is filled, so stack solid water directly underneath it.
///
/// Still when `isAnimating` is false or Reduce Motion is on. Decorative: hidden from accessibility.
struct WaveBand: View {
    private let height: CGFloat
    private let speed: Double
    private let isAnimating: Bool
    private let front: Color?
    private let back: Color?
    private let showsBack: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.tide) private var tide

    /// Phase bookkeeping so that changing the speed never makes the wave jump.
    @State private var anchorDate: Date = Date()
    @State private var accumulated: Double = 0

    /// - Parameters:
    ///   - height: total height of the band (wave crests touch its top edge).
    ///   - speed: drift speed multiplier; 1 = one wavelength in about 7 seconds.
    ///   - isAnimating: `false` freezes the wave where it is.
    ///   - front: front wave colour; `nil` uses `tide.water`.
    ///   - back: crest wave colour; `nil` uses `tide.waterCrest`.
    ///   - showsBack: `false` draws the front wave only.
    init(
        height: CGFloat,
        speed: Double = 1,
        isAnimating: Bool = true,
        front: Color? = nil,
        back: Color? = nil,
        showsBack: Bool = true
    ) {
        self.height = height
        self.speed = speed
        self.isAnimating = isAnimating
        self.front = front
        self.back = back
        self.showsBack = showsBack
    }

    /// Seconds for the front wave to travel one wavelength at speed 1 (canvas: `drift 7s`).
    static let basePeriod: Double = 7
    /// The crest wave runs the other way at 7/11 of the speed (canvas: `drift 11s reverse`).
    static let backRatio: Double = -7.0 / 11.0

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: effectiveSpeed == 0)) { context in
            WaveBandFrame(
                phase: phase(at: context.date),
                height: height,
                frontColor: front ?? tide.water,
                backColor: back ?? tide.waterCrest,
                showsBack: showsBack
            )
        }
        .frame(height: height)
        .onChange(of: effectiveSpeed) { oldValue, _ in
            rebase(oldSpeed: oldValue)
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private var effectiveSpeed: Double {
        if reduceMotion || !isAnimating {
            return 0
        }
        return max(speed, 0)
    }

    private func phase(at date: Date) -> Double {
        let elapsed: Double = max(date.timeIntervalSince(anchorDate), 0)
        return accumulated + elapsed * effectiveSpeed * (Double.pi * 2 / WaveBand.basePeriod)
    }

    /// Banks the phase travelled at the old speed, so the new speed continues from the same place.
    private func rebase(oldSpeed: Double) {
        let now: Date = Date()
        let elapsed: Double = max(now.timeIntervalSince(anchorDate), 0)
        let travelled: Double = elapsed * oldSpeed * (Double.pi * 2 / WaveBand.basePeriod)
        accumulated = (accumulated + travelled).truncatingRemainder(dividingBy: Double.pi * 2 * 77)
        anchorDate = now
    }
}

/// One still frame of the band.
private struct WaveBandFrame: View {
    let phase: Double
    let height: CGFloat
    let frontColor: Color
    let backColor: Color
    let showsBack: Bool

    private var amplitude: CGFloat {
        return min(11, height * 0.3)
    }

    var body: some View {
        ZStack(alignment: .top) {
            if showsBack {
                WaveShape(
                    phase: phase * WaveBand.backRatio + Double.pi,
                    amplitude: amplitude,
                    wavelength: 300
                )
                .fill(backColor)
                .opacity(0.7)
            }
            WaveShape(phase: phase, amplitude: amplitude, wavelength: 390)
                .fill(frontColor)
                .padding(.top, showsBack ? amplitude * 0.45 : 0)
        }
        .frame(height: height)
    }
}

// MARK: - Static edge

/// A static, decorative wave edge for headers: a wave of the page colour that "cuts" the bottom
/// of a water-coloured header. Place it with `.overlay(alignment: .bottom)`.
struct WaveEdge: View {
    private let color: Color?
    private let height: CGFloat
    private let wavelength: CGFloat

    @Environment(\.tide) private var tide

    /// - Parameter color: fill colour; `nil` uses `tide.background`.
    init(color: Color? = nil, height: CGFloat = 28, wavelength: CGFloat = 342) {
        self.color = color
        self.height = height
        self.wavelength = wavelength
    }

    var body: some View {
        WaveShape(phase: 0.6, amplitude: min(10, height * 0.35), wavelength: wavelength)
            .fill(color ?? tide.background)
            .frame(height: height)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }
}
