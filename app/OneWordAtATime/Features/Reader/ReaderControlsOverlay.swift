// ReaderControlsOverlay.swift — everything that fades in over the reader while it is paused or
// just after a touch (board "S06 Reader — live"): Done and Adjust reading at the top; skip back,
// play / pause, skip forward; the speed stepper and the words pill; Restart; a small status line.
//
// The overlay only draws and reports taps. `ReaderLiveView` owns the session and the visibility.
// Empty areas of the overlay let touches through to the gesture layer underneath.

import SwiftUI

/// What the overlay can ask for.
struct ReaderControlActions {
    let done: () -> Void
    let adjust: () -> Void
    let togglePlay: () -> Void
    let skipBack: () -> Void
    let skipForward: () -> Void
    /// +1 = faster, −1 = slower.
    let stepWPM: (Int) -> Void
    /// +1 = more words, −1 = fewer.
    let stepWords: (Int) -> Void
    let restart: () -> Void
    let dismissHint: () -> Void
}

struct ReaderControlsOverlay: View {
    let title: String
    let isPlaying: Bool
    let wpm: Int
    let groupSize: Int
    let completedWords: Int
    let tokenCount: Int
    let progress: Double
    let showsHint: Bool
    let actions: ReaderControlActions

    @Environment(\.verticalSizeClass) private var verticalSizeClass

    /// Room kept under the status line for the 4 pt progress line.
    private static let statusBottomGap: CGFloat = ReaderProgressFooter.bottomGap + TideProgressLine.thickness + 8

    var body: some View {
        Group {
            if verticalSizeClass == UserInterfaceSizeClass.compact {
                compactLayout
            } else {
                regularLayout
            }
        }
        .padding(.horizontal, TideSpace.screenMargin)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    // MARK: Portrait

    private var regularLayout: some View {
        VStack(spacing: 0) {
            ReaderTopBar(showsRestart: false, actions: actions)
                .padding(.top, TideSpace.s)
            if showsHint {
                ReaderHintCard(showsAnimation: true, onDismiss: actions.dismissHint)
                    .padding(.top, TideSpace.m)
            }
            Spacer(minLength: TideSpace.s)
            ReaderTransportRow(isPlaying: isPlaying, playSize: 84, spacing: 22, actions: actions)
            ReaderStepperRow(wpm: wpm, groupSize: groupSize, actions: actions)
                .padding(.top, TideSpace.l)
            ReaderRestartButton(action: actions.restart)
                .padding(.top, TideSpace.s)
            Spacer(minLength: TideSpace.s)
                .frame(maxHeight: 64)
            statusRow
        }
    }

    // MARK: Landscape (compact height)

    private var compactLayout: some View {
        VStack(spacing: 0) {
            ReaderTopBar(showsRestart: true, actions: actions)
                .padding(.top, TideSpace.s)
            if showsHint {
                ReaderHintCard(showsAnimation: false, onDismiss: actions.dismissHint)
                    .frame(maxWidth: 440)
                    .padding(.top, TideSpace.xs)
            }
            Spacer(minLength: TideSpace.xs)
            HStack(alignment: .center, spacing: 14) {
                ReaderTransportRow(isPlaying: isPlaying, playSize: 60, spacing: 14, actions: actions)
                ReaderSpeedStepper(wpm: wpm, actions: actions)
                ReaderWordsStepper(groupSize: groupSize, actions: actions)
            }
            statusRow
                .padding(.top, TideSpace.s)
        }
    }

    private var statusRow: some View {
        ReaderStatusRow(
            title: title,
            completedWords: completedWords,
            tokenCount: tokenCount,
            progress: progress
        )
        .padding(.bottom, ReaderControlsOverlay.statusBottomGap)
    }
}

// MARK: - Top bar

private struct ReaderTopBar: View {
    let showsRestart: Bool
    let actions: ReaderControlActions

    @Environment(Localization.self) private var loc

    var body: some View {
        HStack(alignment: .center, spacing: TideSpace.s) {
            ReaderCapsuleButton(
                title: loc("Done"),
                systemImage: nil,
                identifier: "reader.done",
                action: actions.done
            )
            Spacer(minLength: TideSpace.s)
            if showsRestart {
                ReaderRestartButton(action: actions.restart)
                Spacer(minLength: TideSpace.s)
            }
            ReaderCapsuleButton(
                title: loc("Adjust reading"),
                systemImage: "slider.horizontal.3",
                identifier: "reader.adjust",
                action: actions.adjust
            )
        }
    }
}

/// A 44 pt high `surfaceElevated` capsule with a label (and an optional leading glyph).
private struct ReaderCapsuleButton: View {
    let title: String
    let systemImage: String?
    let identifier: String
    let action: () -> Void

    @Environment(\.tide) private var tide

    var body: some View {
        Button(action: action) {
            HStack(spacing: TideSpace.s) {
                if let systemImage: String = systemImage {
                    Image(systemName: systemImage)
                        .accessibilityHidden(true)
                }
                Text(verbatim: title)
                    .lineLimit(1)
            }
            .font(TideFont.label)
            .foregroundStyle(tide.primaryText)
            .padding(.horizontal, 18)
            .frame(minHeight: TideLayout.touchMin)
            .background(Capsule().fill(tide.surfaceElevated))
            .contentShape(Capsule())
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityIdentifier(identifier)
    }
}

// MARK: - Transport

private struct ReaderTransportRow: View {
    let isPlaying: Bool
    let playSize: CGFloat
    let spacing: CGFloat
    let actions: ReaderControlActions

    @Environment(Localization.self) private var loc

    var body: some View {
        HStack(alignment: .center, spacing: spacing) {
            ReaderRoundButton(
                systemName: "chevron.left.2",
                label: loc("Skip back one group"),
                identifier: "reader.skipBack",
                action: actions.skipBack
            )
            ReaderPlayButton(isPlaying: isPlaying, size: playSize, action: actions.togglePlay)
            ReaderRoundButton(
                systemName: "chevron.right.2",
                label: loc("Skip forward one group"),
                identifier: "reader.skipForward",
                action: actions.skipForward
            )
        }
        .environment(\.layoutDirection, LayoutDirection.leftToRight)
    }
}

/// A 52 pt `surface` circle with a card shadow.
private struct ReaderRoundButton: View {
    let systemName: String
    let label: String
    let identifier: String
    let action: () -> Void

    @Environment(\.tide) private var tide

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(Font.system(size: 17, weight: .bold))
                .foregroundStyle(tide.primaryText)
                .frame(width: 52, height: 52)
                .background(Circle().fill(tide.surface))
                .contentShape(Circle())
        }
        .buttonStyle(TidePressScaleStyle())
        .tideCardShadow()
        .accessibilityLabel(Text(verbatim: label))
        .accessibilityIdentifier(identifier)
    }
}

/// The play / pause button, drawn in SwiftUI so it is a solid disc in every theme: Aqua with an
/// Abyss glyph in dark, Abyss with a Foam glyph in light and sepia. The two glyphs cross-fade
/// with a small scale (no motion under Reduce Motion).
private struct ReaderPlayButton: View {
    let isPlaying: Bool
    let size: CGFloat
    let action: () -> Void

    @Environment(\.tide) private var tide
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(Localization.self) private var loc

    private var discColor: Color {
        return tide.isDark ? TideBrand.aqua : TideBrand.abyss
    }

    private var glyphColor: Color {
        return tide.isDark ? TideBrand.abyss : TideBrand.foam
    }

    private var glyphFont: Font {
        return Font.system(size: size * 0.36, weight: .bold)
    }

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(discColor)
                Image(systemName: "play.fill")
                    .font(glyphFont)
                    .foregroundStyle(glyphColor)
                    .offset(x: size * 0.03, y: 0)
                    .opacity(isPlaying ? 0.0 : 1.0)
                    .scaleEffect(isPlaying ? 0.6 : 1.0)
                Image(systemName: "pause.fill")
                    .font(glyphFont)
                    .foregroundStyle(glyphColor)
                    .opacity(isPlaying ? 1.0 : 0.0)
                    .scaleEffect(isPlaying ? 1.0 : 0.6)
            }
            .frame(width: size, height: size)
            .animation(reduceMotion ? nil : Animation.easeOut(duration: 0.18), value: isPlaying)
            .environment(\.layoutDirection, LayoutDirection.leftToRight)
            .contentShape(Circle())
        }
        .buttonStyle(TidePressScaleStyle())
        .tideFloatingShadow()
        .accessibilityLabel(Text(verbatim: loc(isPlaying ? "Pause" : "Play")))
        .accessibilityIdentifier("reader.playPause")
    }
}

// MARK: - Steppers

/// Speed stepper and words pill side by side; stacked when they do not fit (large type).
private struct ReaderStepperRow: View {
    let wpm: Int
    let groupSize: Int
    let actions: ReaderControlActions

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 10) {
                ReaderSpeedStepper(wpm: wpm, actions: actions)
                ReaderWordsStepper(groupSize: groupSize, actions: actions)
            }
            VStack(alignment: .center, spacing: 10) {
                ReaderSpeedStepper(wpm: wpm, actions: actions)
                ReaderWordsStepper(groupSize: groupSize, actions: actions)
            }
        }
    }
}

private struct ReaderSpeedStepper: View {
    let wpm: Int
    let actions: ReaderControlActions

    @Environment(Localization.self) private var loc

    var body: some View {
        ReaderStepper(
            valueText: ReaderFormat.wpmShort(wpm),
            spokenValue: loc.wordsPerMinuteSpoken(wpm),
            valueMinWidth: 76,
            minusLabel: loc("Slower"),
            plusLabel: loc("Faster"),
            minusIdentifier: "reader.wpmDown",
            plusIdentifier: "reader.wpmUp",
            valueIdentifier: "reader.wpmValue",
            canDecrease: wpm > ReaderLimits.wpmRange.lowerBound,
            canIncrease: wpm < ReaderLimits.wpmRange.upperBound,
            onMinus: { actions.stepWPM(-1) },
            onPlus: { actions.stepWPM(1) }
        )
    }
}

private struct ReaderWordsStepper: View {
    let groupSize: Int
    let actions: ReaderControlActions

    @Environment(Localization.self) private var loc

    var body: some View {
        ReaderStepper(
            valueText: "\(groupSize) " + loc.wordsUnit(groupSize),
            spokenValue: loc.wordsOnScreenSpoken(groupSize),
            valueMinWidth: 60,
            minusLabel: loc("Fewer words"),
            plusLabel: loc("More words"),
            minusIdentifier: "reader.wordsDown",
            plusIdentifier: "reader.wordsUp",
            valueIdentifier: "reader.wordsValue",
            canDecrease: groupSize > ReaderLimits.groupRange.lowerBound,
            canIncrease: groupSize < ReaderLimits.groupRange.upperBound,
            onMinus: { actions.stepWords(-1) },
            onPlus: { actions.stepWords(1) }
        )
    }
}

/// − value + in a 48 pt `surface` capsule.
private struct ReaderStepper: View {
    let valueText: String
    let spokenValue: String
    let valueMinWidth: CGFloat
    let minusLabel: String
    let plusLabel: String
    let minusIdentifier: String
    let plusIdentifier: String
    let valueIdentifier: String
    let canDecrease: Bool
    let canIncrease: Bool
    let onMinus: () -> Void
    let onPlus: () -> Void

    @Environment(\.tide) private var tide

    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            ReaderStepperButton(
                systemName: "minus",
                label: minusLabel,
                spokenValue: spokenValue,
                identifier: minusIdentifier,
                isEnabled: canDecrease,
                action: onMinus
            )
            Text(verbatim: valueText)
                .font(Font.subheadline.weight(.bold))
                .monospacedDigit()
                .lineLimit(1)
                .foregroundStyle(tide.primaryText)
                .fixedSize()
                .frame(minWidth: valueMinWidth)
                .accessibilityLabel(Text(verbatim: spokenValue))
                .accessibilityIdentifier(valueIdentifier)
            ReaderStepperButton(
                systemName: "plus",
                label: plusLabel,
                spokenValue: spokenValue,
                identifier: plusIdentifier,
                isEnabled: canIncrease,
                action: onPlus
            )
        }
        .frame(height: 48)
        .background(Capsule().fill(tide.surface))
        .tideCardShadow()
    }
}

private struct ReaderStepperButton: View {
    let systemName: String
    let label: String
    let spokenValue: String
    let identifier: String
    let isEnabled: Bool
    let action: () -> Void

    @Environment(\.tide) private var tide

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(Font.system(size: 17, weight: .semibold))
                .foregroundStyle(tide.primaryText)
                .frame(width: TideLayout.touchMin, height: 48)
                .contentShape(Rectangle())
        }
        .buttonStyle(TidePressScaleStyle())
        .opacity(isEnabled ? 1.0 : 0.3)
        .disabled(!isEnabled)
        .accessibilityLabel(Text(verbatim: label))
        .accessibilityValue(Text(verbatim: spokenValue))
        .accessibilityIdentifier(identifier)
    }
}

// MARK: - Restart and status

private struct ReaderRestartButton: View {
    let action: () -> Void

    @Environment(Localization.self) private var loc

    var body: some View {
        Button(action: action) {
            Text(verbatim: loc("Restart"))
        }
        .buttonStyle(TideTextButtonStyle(underlined: true))
        .accessibilityLabel(Text(verbatim: loc("Restart")))
        .accessibilityIdentifier("reader.restart")
    }
}

/// "The Last Train Home" … "42 / 310 words · 14%". Sits on the page or on the water, so both
/// texts use `primaryText`.
private struct ReaderStatusRow: View {
    let title: String
    let completedWords: Int
    let tokenCount: Int
    let progress: Double

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: TideSpace.m) {
            Text(verbatim: title)
                .lineLimit(1)
                .truncationMode(.tail)
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            Text(verbatim: ReaderFormat.status(completed: completedWords, total: tokenCount, progress: progress, unit: loc.wordsUnit(tokenCount)))
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
                .accessibilityLabel(
                    Text(verbatim: ReaderFormat.statusSpoken(completed: completedWords, total: tokenCount, progress: progress))
                )
                .accessibilityIdentifier("reader.status")
        }
        .font(Font.caption.weight(.semibold))
        .foregroundStyle(tide.primaryText)
        .allowsHitTesting(false)
    }
}
