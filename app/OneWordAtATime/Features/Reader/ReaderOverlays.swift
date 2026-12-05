// ReaderOverlays.swift — the two transient overlays shown while dragging (spec §5, boards
// "S06 Swipe ↔ speed" and "S06 Swipe ↕ words"), and the 4 pt progress line's placement.
//
// Everything here is decorative feedback for a gesture: hidden from accessibility and never
// hit-testable. The stepper, the pill and the sheet are the accessible twins.

import SwiftUI

enum ReaderTransientOverlay: Equatable {
    case none
    case speed
    case words
}

// MARK: - Placement

/// Places the speed overlay under the word and the droplet rail on the right edge.
/// Lives inside the safe area; the focal line is converted from full-screen coordinates.
struct ReaderTransientLayer: View {
    let kind: ReaderTransientOverlay
    let wpm: Int
    let groupSize: Int
    let fontSize: ReaderFontSize
    let swipeLeftIsFaster: Bool
    let isCompact: Bool

    var body: some View {
        GeometryReader { proxy in
            ReaderTransientContent(
                kind: kind,
                wpm: wpm,
                groupSize: groupSize,
                fontSize: fontSize,
                swipeLeftIsFaster: swipeLeftIsFaster,
                isCompact: isCompact,
                size: proxy.size,
                insets: proxy.safeAreaInsets
            )
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct ReaderTransientContent: View {
    let kind: ReaderTransientOverlay
    let wpm: Int
    let groupSize: Int
    let fontSize: ReaderFontSize
    let swipeLeftIsFaster: Bool
    let isCompact: Bool
    let size: CGSize
    let insets: EdgeInsets

    private var focalY: CGFloat {
        return ReaderGeometry.focalY(height: size.height, insets: insets)
    }

    /// Just under the word (and its lower tick).
    private var belowWordY: CGFloat {
        let gap: CGFloat = isCompact ? 4 : 16
        return focalY + ReaderGeometry.wordHalfHeight(fontSize) + gap
    }

    private var railCentreY: CGFloat {
        let halfRail: CGFloat = ReaderDropletRail.estimatedHeight / 2
        let lowest: CGFloat = halfRail + 8
        let highest: CGFloat = max(size.height - halfRail - 8, lowest)
        return min(max(focalY, lowest), highest)
    }

    private var railCentreX: CGFloat {
        return size.width - 20 - ReaderDropletRail.width / 2
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            // Always in the tree and shown by opacity alone: exactly one can be visible, and a
            // removal transition can never leave the other one behind.
            ReaderSpeedOverlay(wpm: wpm, swipeLeftIsFaster: swipeLeftIsFaster, isCompact: isCompact)
                .frame(width: size.width)
                .offset(x: 0, y: belowWordY)
                .opacity(kind == ReaderTransientOverlay.speed ? 1.0 : 0.0)
            ReaderDropletRail(groupSize: groupSize)
                .position(x: railCentreX, y: railCentreY)
                .opacity(kind == ReaderTransientOverlay.words ? 1.0 : 0.0)
            ReaderWordsCaption()
                .offset(x: TideSpace.screenMargin, y: belowWordY + 12)
                .opacity(kind == ReaderTransientOverlay.words && !isCompact ? 1.0 : 0.0)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }
}

// MARK: - Speed overlay

/// Large WPM value, eyebrow, and a tick scale sliding under a fixed Koi marker.
struct ReaderSpeedOverlay: View {
    let wpm: Int
    let swipeLeftIsFaster: Bool
    let isCompact: Bool

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    private var numberSize: CGFloat {
        return isCompact ? 60 : 128
    }

    var body: some View {
        VStack(spacing: 0) {
            Text(verbatim: "\(wpm)")
                .font(TideFont.display(numberSize, weight: .regular))
                .tracking(-0.04 * numberSize)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(tide.primaryText)
                .frame(height: numberSize * 0.94)
            Text(verbatim: loc("words per minute"))
                .tideEyebrow(color: tide.primaryText)
            ReaderSpeedTrack(wpm: wpm, swipeLeftIsFaster: swipeLeftIsFaster)
                .frame(maxWidth: 342)
                .padding(.top, isCompact ? 8 : 26)
            if !isCompact {
                ReaderSpeedCaptions(swipeLeftIsFaster: swipeLeftIsFaster)
                    .frame(maxWidth: 342)
                    .padding(.top, 10)
            }
        }
        .padding(.horizontal, TideSpace.screenMargin)
    }
}

/// 44 pt high: ticks every 14 pt (one per 25 WPM), faded at both ends, Koi marker in the middle.
private struct ReaderSpeedTrack: View {
    let wpm: Int
    let swipeLeftIsFaster: Bool

    @Environment(\.tide) private var tide
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var position: Double {
        let clamped: Int = ReaderLimits.clampWPM(wpm)
        return Double(clamped - ReaderLimits.wpmRange.lowerBound) / Double(ReaderLimits.wpmStep)
    }

    private var stepCount: Int {
        return (ReaderLimits.wpmRange.upperBound - ReaderLimits.wpmRange.lowerBound) / ReaderLimits.wpmStep
    }

    /// Faster values lie on the side the finger comes from: to the right when left means faster.
    private var spacing: CGFloat {
        return swipeLeftIsFaster ? 14 : -14
    }

    private var fade: LinearGradient {
        let stops: [Gradient.Stop] = [
            Gradient.Stop(color: Color.clear, location: 0),
            Gradient.Stop(color: Color.black, location: 0.3),
            Gradient.Stop(color: Color.black, location: 0.7),
            Gradient.Stop(color: Color.clear, location: 1)
        ]
        return LinearGradient(stops: stops, startPoint: UnitPoint.leading, endPoint: UnitPoint.trailing)
    }

    var body: some View {
        ZStack {
            ReaderTickScaleShape(position: position, stepCount: stepCount, spacing: spacing)
                .fill(tide.primaryText)
                .opacity(0.55)
                .mask { fade }
                .padding(.vertical, 8)
                .animation(reduceMotion ? nil : Animation.easeOut(duration: 0.12), value: wpm)
            Capsule()
                .fill(tide.pivot)
                .frame(width: 4, height: 44)
        }
        .frame(height: 44)
    }
}

/// One 2 pt tick per step; the tick for `position` sits at the horizontal centre.
struct ReaderTickScaleShape: Shape {
    var position: Double
    var stepCount: Int
    var spacing: CGFloat

    var animatableData: Double {
        get { return position }
        set { position = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path: Path = Path()
        guard stepCount >= 0, rect.width > 0, rect.height > 0 else { return path }
        var index: Int = 0
        while index <= stepCount {
            let offset: CGFloat = (CGFloat(index) - CGFloat(position)) * spacing
            let x: CGFloat = rect.midX + offset
            if x >= rect.minX && x <= rect.maxX {
                path.addRect(CGRect(x: x - 1, y: rect.minY, width: 2, height: rect.height))
            }
            index += 1
        }
        return path
    }
}

private struct ReaderSpeedCaptions: View {
    let swipeLeftIsFaster: Bool

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    var body: some View {
        HStack(spacing: TideSpace.s) {
            Text(verbatim: loc(swipeLeftIsFaster ? "← faster" : "← slower"))
            Spacer(minLength: 0)
            Text(verbatim: loc("100 – 900 · steps of 25"))
                .opacity(0.75)
            Spacer(minLength: 0)
            Text(verbatim: loc(swipeLeftIsFaster ? "slower →" : "faster →"))
        }
        .font(Font.footnote.weight(.semibold))
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .foregroundStyle(tide.primaryText)
    }
}

// MARK: - Droplet rail

/// Five droplets in an Abyss capsule, filled from the bottom up to the group size, with the
/// count underneath. Brand colours on purpose: the rail looks the same in every theme.
struct ReaderDropletRail: View {
    let groupSize: Int

    static let width: CGFloat = 52
    /// Capsule (14 + 5 × 16 + 4 × 12 + 14) plus the two-line label under it.
    static let estimatedHeight: CGFloat = 156 + 8 + 30
    private static let order: [Int] = [5, 4, 3, 2, 1]

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    var body: some View {
        VStack(spacing: 8) {
            VStack(spacing: 12) {
                ForEach(ReaderDropletRail.order, id: \.self) { (index: Int) in
                    ReaderDroplet(isFilled: index <= groupSize, isCurrent: index == groupSize)
                }
            }
            .padding(.vertical, 14)
            .frame(width: ReaderDropletRail.width)
            .background(Capsule().fill(TideBrand.abyss))
            .overlay(Capsule().stroke(tide.isDark ? tide.border : Color.clear, lineWidth: 1))
            .tideFloatingShadow()
            Text(verbatim: "\(groupSize)\n" + loc.wordsUnit(groupSize))
                .font(Font.caption.weight(.bold))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .foregroundStyle(tide.primaryText)
                .frame(width: ReaderDropletRail.width)
        }
        .dynamicTypeSize(DynamicTypeSize.large)
    }
}

/// A 16 pt square with three round corners, turned 45° so the sharp corner points down.
private struct ReaderDroplet: View {
    let isFilled: Bool
    let isCurrent: Bool

    private static let emptyHex: UInt32 = 0x5C8088

    private var shape: UnevenRoundedRectangle {
        return UnevenRoundedRectangle(
            topLeadingRadius: 8,
            bottomLeadingRadius: 0,
            bottomTrailingRadius: 8,
            topTrailingRadius: 8,
            style: RoundedCornerStyle.circular
        )
    }

    var body: some View {
        ZStack {
            if isFilled {
                shape.fill(TideBrand.aqua)
            } else {
                shape.stroke(Color(hex: ReaderDroplet.emptyHex), lineWidth: 2)
            }
            if isCurrent {
                shape.fill(TideBrand.foam)
                    .scaleEffect(0.5)
            }
        }
        .frame(width: 16, height: 16)
        .rotationEffect(Angle.degrees(-45))
        .environment(\.layoutDirection, LayoutDirection.leftToRight)
    }
}

private struct ReaderWordsCaption: View {
    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    var body: some View {
        Text(verbatim: loc("↑ more words · ↓ fewer\nApplies from the next group."))
            .font(Font.footnote.weight(.semibold))
            .lineSpacing(2)
            .multilineTextAlignment(.leading)
            .foregroundStyle(tide.primaryText)
            .opacity(0.8)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Progress line

/// The 4 pt line, 24 pt from each side and just above the bottom safe-area edge.
struct ReaderProgressFooter: View {
    let progress: Double

    /// Distance from the bottom safe-area edge to the bottom of the line.
    static let bottomGap: CGFloat = 8

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            TideProgressLine(progress: progress)
        }
        .padding(.horizontal, TideSpace.screenMargin)
        .padding(.bottom, ReaderProgressFooter.bottomGap)
        .allowsHitTesting(false)
    }
}
