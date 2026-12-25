// ReaderCompletionView.swift — "The end. For now." (board "S06 Completion").
//
// The flood: the whole screen is water, edge to edge and under the safe areas. A deeper sea with
// a drifting crest covers the lower part, and a foam sun rises from behind its waterline with a
// soft halo and three short reflections. Everything is drawn in SwiftUI (no Lottie), so there is
// no canvas edge anywhere. The sun slides up with `TideMotion.tideRise`; under Reduce Motion it
// is simply there.
//
// All text sits on water and uses `primaryText` (never Foam on aqua). Nothing loops the text.

import SwiftUI

struct ReaderCompletionView: View {
    let title: String
    /// "Read in 3 min 20 s"; nil hides the line.
    let elapsedLabel: String?
    let onReadAgain: () -> Void
    let onBack: () -> Void
    /// Non-nil only when this text has a quiz: shows the "What was it about?" button.
    var onQuiz: (() -> Void)? = nil

    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var hasRisen: Bool = false

    private var isCompact: Bool {
        return verticalSizeClass == UserInterfaceSizeClass.compact
    }

    private var metrics: ReaderCompletionMetrics {
        return isCompact ? ReaderCompletionMetrics.compact : ReaderCompletionMetrics.regular
    }

    var body: some View {
        ZStack {
            ReaderCompletionBackdrop(metrics: metrics, hasRisen: hasRisen)
            ReaderCompletionContent(
                metrics: metrics,
                isCompact: isCompact,
                title: title,
                elapsedLabel: elapsedLabel,
                onReadAgain: onReadAgain,
                onBack: onBack,
                onQuiz: onQuiz
            )
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .onAppear {
            rise()
        }
    }

    private func rise() {
        guard !hasRisen else { return }
        if reduceMotion {
            hasRisen = true
        } else {
            withAnimation(TideMotion.tideRise) {
                hasRisen = true
            }
        }
    }
}

// MARK: - Metrics

/// Where the waterline and the sun sit, as fractions of the FULL screen.
struct ReaderCompletionMetrics: Equatable {
    /// Waterline of the deeper sea, from the top.
    let waterline: CGFloat
    /// Horizontal centre of the sun.
    let sunX: CGFloat
    let sunDiameter: CGFloat
    /// How far the sun's centre ends up above the waterline.
    let sunLift: CGFloat

    static let regular: ReaderCompletionMetrics = ReaderCompletionMetrics(
        waterline: 0.36,
        sunX: 0.5,
        sunDiameter: 170,
        sunLift: 46
    )

    static let compact: ReaderCompletionMetrics = ReaderCompletionMetrics(
        waterline: 0.50,
        sunX: 0.22,
        sunDiameter: 110,
        sunLift: 30
    )
}

// MARK: - Backdrop (full bleed, decorative)

private struct ReaderCompletionBackdrop: View {
    let metrics: ReaderCompletionMetrics
    let hasRisen: Bool

    var body: some View {
        GeometryReader { proxy in
            ReaderCompletionScene(metrics: metrics, hasRisen: hasRisen, size: proxy.size)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct ReaderCompletionScene: View {
    let metrics: ReaderCompletionMetrics
    let hasRisen: Bool
    let size: CGSize

    @Environment(\.tide) private var tide

    private var waterlineY: CGFloat {
        return size.height * metrics.waterline
    }

    private var sunCentreX: CGFloat {
        return size.width * metrics.sunX
    }

    /// Top of the sea layer: its crest's mid-line sits on the waterline.
    private var seaTop: CGFloat {
        return waterlineY - ReaderCompletionSea.crestHeight * 0.3
    }

    private var seaHeight: CGFloat {
        return max(size.height - seaTop, 0)
    }

    /// Before rising the sun is wholly under the sea layer, which is drawn over it.
    private var sunHiddenOffset: CGFloat {
        return metrics.sunDiameter * 1.2 + metrics.sunLift
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(tide.water)
            ReaderCompletionSun(diameter: metrics.sunDiameter)
                .position(x: sunCentreX, y: waterlineY - metrics.sunLift)
                .offset(x: 0, y: hasRisen ? 0 : sunHiddenOffset)
            ReaderCompletionSea()
                .frame(width: size.width, height: seaHeight, alignment: .top)
                .offset(x: 0, y: seaTop)
            ReaderCompletionReflections()
                .position(x: sunCentreX, y: waterlineY + 46)
                .opacity(hasRisen ? 1.0 : 0.0)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipped()
    }
}

/// The deeper sea: a drifting crest over solid water, stretched to any width.
private struct ReaderCompletionSea: View {
    static let crestHeight: CGFloat = 40

    @Environment(\.tide) private var tide

    var body: some View {
        ZStack(alignment: .top) {
            Rectangle()
                .fill(tide.waterDeep)
                .padding(.top, ReaderCompletionSea.crestHeight - 1)
            WaveBand(
                height: ReaderCompletionSea.crestHeight,
                speed: 0.8,
                isAnimating: true,
                front: tide.waterDeep,
                back: nil,
                showsBack: false
            )
        }
    }
}

/// A foam disc with two soft halo rings. Brand foam in every theme: it is a graphic, not text.
private struct ReaderCompletionSun: View {
    let diameter: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .stroke(TideBrand.foam.opacity(0.22), lineWidth: 2)
                .frame(width: diameter * 1.7, height: diameter * 1.7)
            Circle()
                .stroke(TideBrand.foam.opacity(0.45), lineWidth: 2)
                .frame(width: diameter * 1.32, height: diameter * 1.32)
            Circle()
                .fill(TideBrand.foam)
                .frame(width: diameter, height: diameter)
        }
        .frame(width: diameter * 1.7, height: diameter * 1.7)
    }
}

/// Three short foam lines under the sun, each shorter than the one above.
private struct ReaderCompletionReflections: View {
    var body: some View {
        VStack(alignment: .center, spacing: 12) {
            Capsule()
                .fill(TideBrand.foam.opacity(0.9))
                .frame(width: 120, height: 4)
            Capsule()
                .fill(TideBrand.foam.opacity(0.7))
                .frame(width: 80, height: 4)
            Capsule()
                .fill(TideBrand.foam.opacity(0.5))
                .frame(width: 46, height: 4)
        }
    }
}

// MARK: - Content (inside the safe area)

private struct ReaderCompletionContent: View {
    let metrics: ReaderCompletionMetrics
    let isCompact: Bool
    let title: String
    let elapsedLabel: String?
    let onReadAgain: () -> Void
    let onBack: () -> Void
    let onQuiz: (() -> Void)?

    var body: some View {
        GeometryReader { proxy in
            ReaderCompletionLayout(
                metrics: metrics,
                isCompact: isCompact,
                title: title,
                elapsedLabel: elapsedLabel,
                onReadAgain: onReadAgain,
                onBack: onBack,
                onQuiz: onQuiz,
                size: proxy.size,
                insets: proxy.safeAreaInsets
            )
        }
    }
}

private struct ReaderCompletionLayout: View {
    let metrics: ReaderCompletionMetrics
    let isCompact: Bool
    let title: String
    let elapsedLabel: String?
    let onReadAgain: () -> Void
    let onBack: () -> Void
    let onQuiz: (() -> Void)?
    let size: CGSize
    let insets: EdgeInsets

    /// Space above the text in portrait: down to the waterline (converted from full-screen
    /// coordinates) and past the reflections.
    private var textTop: CGFloat {
        let fullHeight: CGFloat = size.height + insets.top + insets.bottom
        let waterlineLocal: CGFloat = fullHeight * metrics.waterline - insets.top
        return max(waterlineLocal + 84, 0)
    }

    var body: some View {
        Group {
            if isCompact {
                compactLayout
            } else {
                regularLayout
            }
        }
        .frame(width: size.width, height: size.height)
    }

    /// iPhone SE height: three buttons and a two-line headline at full size do not fit.
    private var isShort: Bool {
        return size.height < 700
    }

    private var regularLayout: some View {
        VStack(spacing: 0) {
            // Gives way when large type needs the room, so the buttons never leave the screen.
            Color.clear
                .frame(minHeight: 0, maxHeight: textTop)
                .layoutPriority(1)
            ReaderCompletionText(
                title: title,
                elapsedLabel: elapsedLabel,
                headlineSize: isShort ? 40 : 52,
                alignment: HorizontalAlignment.center
            )
            .layoutPriority(2)
            Spacer(minLength: TideSpace.s)
            ReaderCompletionButtons(isCompact: false, onReadAgain: onReadAgain, onBack: onBack, onQuiz: onQuiz)
                .padding(.bottom, TideSpace.s)
                .layoutPriority(2)
        }
        .padding(.horizontal, TideSpace.screenMargin)
    }

    /// Landscape: the sun rises on the left; text and buttons take the right-hand side.
    private var compactLayout: some View {
        HStack(alignment: .center, spacing: 0) {
            Color.clear
                .frame(width: size.width * 0.42)
            VStack(alignment: .leading, spacing: TideSpace.m) {
                ReaderCompletionText(
                    title: title,
                    elapsedLabel: elapsedLabel,
                    headlineSize: 34,
                    alignment: HorizontalAlignment.leading
                )
                ReaderCompletionButtons(isCompact: true, onReadAgain: onReadAgain, onBack: onBack, onQuiz: onQuiz)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, TideSpace.screenMargin)
        .padding(.vertical, TideSpace.s)
    }
}

// MARK: - Pieces

private struct ReaderCompletionText: View {
    let title: String
    let elapsedLabel: String?
    let headlineSize: CGFloat
    let alignment: HorizontalAlignment

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    private var textAlignment: TextAlignment {
        return alignment == HorizontalAlignment.leading ? TextAlignment.leading : TextAlignment.center
    }

    var body: some View {
        VStack(alignment: alignment, spacing: 0) {
            TideHeadline(loc("The end. For now."), size: headlineSize, color: tide.primaryText)
                .multilineTextAlignment(textAlignment)
                .accessibilityIdentifier("completion.title")
            Text(verbatim: title)
                .font(Font.callout.weight(.semibold))
                .foregroundStyle(tide.primaryText)
                .multilineTextAlignment(textAlignment)
                .lineLimit(3)
                .padding(.top, 14)
                .accessibilityIdentifier("completion.pieceTitle")
            if let elapsedLabel: String = elapsedLabel {
                Text(verbatim: elapsedLabel)
                    .font(Font.subheadline)
                    .foregroundStyle(tide.primaryText)
                    .multilineTextAlignment(textAlignment)
                    .padding(.top, TideSpace.xs)
                    .accessibilityIdentifier("completion.elapsed")
            }
        }
    }
}

private struct ReaderCompletionButtons: View {
    let isCompact: Bool
    let onReadAgain: () -> Void
    let onBack: () -> Void
    let onQuiz: (() -> Void)?

    @Environment(Localization.self) private var loc

    var body: some View {
        Group {
            if isCompact {
                HStack(alignment: .center, spacing: TideSpace.l) {
                    if let onQuiz: () -> Void = onQuiz {
                        quiz(onQuiz, fullWidth: false)
                    }
                    readAgain(fullWidth: false)
                    back
                }
            } else {
                VStack(alignment: .center, spacing: 10) {
                    if let onQuiz: () -> Void = onQuiz {
                        quiz(onQuiz, fullWidth: true)
                    }
                    readAgain(fullWidth: true)
                    back
                }
            }
        }
    }

    private func quiz(_ action: @escaping () -> Void, fullWidth: Bool) -> some View {
        Button(action: action) {
            Label {
                Text(verbatim: loc("What was it about?"))
            } icon: {
                Image(systemName: "drop.fill")
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(TideSecondaryButtonStyle(fullWidth: fullWidth))
        .accessibilityLabel(Text(verbatim: loc("What was it about? Take a short quiz.")))
        .accessibilityIdentifier("completion.quiz")
    }

    private func readAgain(fullWidth: Bool) -> some View {
        Button(action: onReadAgain) {
            Label {
                Text(verbatim: loc("Read again"))
            } icon: {
                Image(systemName: "arrow.counterclockwise")
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(TidePrimaryButtonStyle(fullWidth: fullWidth))
        .accessibilityLabel(Text(verbatim: loc("Read again")))
        .accessibilityIdentifier("completion.again")
    }

    private var back: some View {
        Button(action: onBack) {
            Text(verbatim: loc("Back to library"))
        }
        .buttonStyle(TideTextButtonStyle(underlined: true))
        .accessibilityLabel(Text(verbatim: loc("Back to library")))
        .accessibilityIdentifier("completion.back")
    }
}
