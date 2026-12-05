// ReaderAdjustSheet.swift — the "Make it yours" sheet (board "S06 Make it yours").
//
// Every change is applied at once: speed, words and punctuation pauses go to the session AND to
// the preferences; theme and font size go to the preferences, which the reader behind the sheet
// observes. The presenter pauses playback before showing the sheet.

import SwiftUI

struct ReaderAdjustSheet: View {
    let session: ReaderSession
    let preferences: Preferences
    let onClose: () -> Void

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ReaderSheetHeader(onClose: onClose)
                ReaderSheetSpeedCard(wpm: session.wpm, onChange: { (value: Int) in setWPM(value) })
                ReaderSheetSection(title: loc("Words on screen")) {
                    ReaderSheetWordsPicker(selected: session.groupSize, onPick: { (value: Int) in setGroupSize(value) })
                }
                ReaderSheetSection(title: loc("Theme")) {
                    ReaderSheetThemePicker(selected: preferences.theme, onPick: { (theme: ReaderTheme) in setTheme(theme) })
                }
                ReaderSheetSection(title: loc("Font size")) {
                    ReaderSheetFontPicker(selected: preferences.fontSize, onPick: { (size: ReaderFontSize) in setFontSize(size) })
                }
                ReaderSheetPausesToggle(isOn: preferences.punctuationPauses, onChange: { (isOn: Bool) in setPunctuationPauses(isOn) })
                ReaderSheetPeekToggle(isOn: preferences.peekEnabled, onChange: { (isOn: Bool) in setPeekEnabled(isOn) })
                ReaderSheetResetButton(action: { resetToDefaults() })
            }
            .padding(.horizontal, TideSpace.screenMargin)
            .padding(.top, TideSpace.xl)
            .padding(.bottom, TideSpace.xl)
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([PresentationDetent.medium, PresentationDetent.large])
        .presentationCornerRadius(TideRadius.sheet)
        .presentationBackground(tide.surface)
        .presentationDragIndicator(.visible)
    }

    // MARK: Changes

    private func setPunctuationPauses(_ isOn: Bool) {
        preferences.punctuationPauses = isOn
        session.setPunctuationPauses(isOn)
    }

    private func setPeekEnabled(_ isOn: Bool) {
        preferences.peekEnabled = isOn
    }

    private func setWPM(_ value: Int) {
        session.setWPM(value)
        preferences.wpm = session.wpm
    }

    private func setGroupSize(_ value: Int) {
        session.setGroupSize(value)
        preferences.groupSize = session.groupSize
    }

    private func setTheme(_ theme: ReaderTheme) {
        preferences.theme = theme
    }

    private func setFontSize(_ size: ReaderFontSize) {
        preferences.fontSize = size
    }

    private func resetToDefaults() {
        preferences.resetReadingDefaults()
        session.setWPM(preferences.wpm)
        session.setGroupSize(preferences.groupSize)
        session.setPunctuationPauses(preferences.punctuationPauses)
    }
}

// MARK: - Header

private struct ReaderSheetHeader: View {
    let onClose: () -> Void

    @Environment(Localization.self) private var loc

    var body: some View {
        HStack(alignment: .center, spacing: TideSpace.m) {
            TideHeadline(loc("Make it yours"), size: 32)
                .accessibilityIdentifier("sheet.title")
            Spacer(minLength: TideSpace.s)
            TideRoundIconButton(systemName: "xmark", label: loc("Close"), action: onClose)
                .accessibilityIdentifier("sheet.close")
        }
    }
}

// MARK: - Speed

/// The water-coloured card: "Speed", the live value and the slider.
private struct ReaderSheetSpeedCard: View {
    let wpm: Int
    let onChange: (Int) -> Void

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    private var sliderValue: Binding<Double> {
        let current: Double = Double(wpm)
        let report: (Int) -> Void = onChange
        return Binding<Double>(
            get: { return current },
            set: { (newValue: Double) in
                report(Int(newValue.rounded()))
            }
        )
    }

    private var sliderRange: ClosedRange<Double> {
        let lower: Double = Double(ReaderLimits.wpmRange.lowerBound)
        let upper: Double = Double(ReaderLimits.wpmRange.upperBound)
        return lower...upper
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: TideSpace.xs) {
                Text(verbatim: loc("Speed"))
                    .font(Font.footnote.weight(.semibold))
                    .foregroundStyle(tide.primaryText)
                    .accessibilityHidden(true)
                Spacer(minLength: TideSpace.s)
                Text(verbatim: "\(wpm)")
                    .font(TideFont.display(40, weight: .regular))
                    .monospacedDigit()
                    .foregroundStyle(tide.primaryText)
                    .accessibilityLabel(Text(verbatim: loc.wordsPerMinuteSpoken(wpm)))
                    .accessibilityIdentifier("sheet.wpmValue")
                Text(verbatim: loc("WPM"))
                    .font(Font.footnote.weight(.bold))
                    .foregroundStyle(tide.primaryText)
                    .accessibilityHidden(true)
            }
            Slider(value: sliderValue, in: sliderRange, step: Double(ReaderLimits.wpmStep))
                .tint(tide.primaryText)
                .frame(minHeight: TideLayout.touchMin)
                .accessibilityLabel(Text(verbatim: loc("Speed")))
                .accessibilityValue(Text(verbatim: loc.wordsPerMinuteSpoken(wpm)))
                .accessibilityIdentifier("sheet.wpmSlider")
        }
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 6)
        .background(
            RoundedRectangle(cornerRadius: TideRadius.card, style: .continuous)
                .fill(tide.water)
        )
    }
}

// MARK: - Section

/// A small label over a row of choices.
private struct ReaderSheetSection<Content: View>: View {
    private let title: String
    private let content: Content

    @Environment(\.tide) private var tide

    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: TideSpace.s) {
            Text(verbatim: title)
                .font(Font.footnote.weight(.semibold))
                .foregroundStyle(tide.primaryText)
                .accessibilityAddTraits(AccessibilityTraits.isHeader)
            content
        }
    }
}

// MARK: - Words on screen

private struct ReaderSheetWordsPicker: View {
    let selected: Int
    let onPick: (Int) -> Void

    @Environment(Localization.self) private var loc

    private static let options: [Int] = Array(ReaderLimits.groupRange)

    var body: some View {
        HStack(spacing: TideSpace.s) {
            ForEach(ReaderSheetWordsPicker.options, id: \.self) { (count: Int) in
                ReaderSheetChoiceButton(
                    text: "\(count)",
                    pointSize: 22,
                    isSelected: count == selected,
                    spokenLabel: loc.wordsOnScreenSpoken(count),
                    identifier: "sheet.words.\(count)",
                    action: { onPick(count) }
                )
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: loc("Words on screen")))
        .accessibilityValue(Text(verbatim: loc.wordsOnScreenSpoken(selected)))
    }
}

// MARK: - Font size

private struct ReaderSheetFontPicker: View {
    let selected: ReaderFontSize
    let onPick: (ReaderFontSize) -> Void

    @Environment(Localization.self) private var loc

    var body: some View {
        HStack(spacing: TideSpace.s) {
            ForEach(ReaderFontSize.allCases) { (size: ReaderFontSize) in
                ReaderSheetChoiceButton(
                    text: "Aa",
                    pointSize: ReaderSheetFontPicker.samplePointSize(size),
                    isSelected: size == selected,
                    spokenLabel: loc(size.label),
                    identifier: "sheet.font.\(size.rawValue)",
                    action: { onPick(size) }
                )
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: loc("Font size")))
        .accessibilityValue(Text(verbatim: loc(selected.label)))
    }

    private static func samplePointSize(_ size: ReaderFontSize) -> CGFloat {
        switch size {
        case .small:
            return 16
        case .medium:
            return 21
        case .large:
            return 27
        }
    }
}

/// A 52 pt tile in the display serif: `actionFill` when selected, `surfaceElevated` otherwise.
private struct ReaderSheetChoiceButton: View {
    let text: String
    let pointSize: CGFloat
    let isSelected: Bool
    let spokenLabel: String
    let identifier: String
    let action: () -> Void

    @Environment(\.tide) private var tide

    private var traits: AccessibilityTraits {
        if isSelected {
            return AccessibilityTraits.isSelected
        }
        return AccessibilityTraits()
    }

    var body: some View {
        Button(action: action) {
            Text(verbatim: text)
                .font(TideFont.display(pointSize, weight: .regular))
                .foregroundStyle(isSelected ? tide.onAction : tide.primaryText)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(
                    RoundedRectangle(cornerRadius: TideRadius.control, style: .continuous)
                        .fill(isSelected ? tide.actionFill : tide.surfaceElevated)
                )
                .contentShape(RoundedRectangle(cornerRadius: TideRadius.control, style: .continuous))
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityLabel(Text(verbatim: spokenLabel))
        .accessibilityAddTraits(traits)
        .accessibilityIdentifier(identifier)
    }
}

// MARK: - Theme

private struct ReaderSheetThemePicker: View {
    let selected: ReaderTheme
    let onPick: (ReaderTheme) -> Void

    @Environment(Localization.self) private var loc

    var body: some View {
        HStack(spacing: TideSpace.s) {
            ForEach(ReaderTheme.allCases) { (theme: ReaderTheme) in
                ReaderSheetThemeButton(
                    theme: theme,
                    isSelected: theme == selected,
                    action: { onPick(theme) }
                )
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: loc("Theme")))
        .accessibilityValue(Text(verbatim: loc(selected.label)))
    }
}

/// A 76 pt tile: a swatch of the theme's page colour over its name; ringed when selected.
private struct ReaderSheetThemeButton: View {
    let theme: ReaderTheme
    let isSelected: Bool
    let action: () -> Void

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    private var traits: AccessibilityTraits {
        if isSelected {
            return AccessibilityTraits.isSelected
        }
        return AccessibilityTraits()
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ReaderThemeSwatch(theme: theme)
                Text(verbatim: loc(theme.label))
                    .font(Font.footnote.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(tide.primaryText)
            }
            .padding(.horizontal, 2)
            .frame(maxWidth: .infinity, minHeight: 76)
            .background(
                RoundedRectangle(cornerRadius: TideRadius.control, style: .continuous)
                    .fill(tide.background)
            )
            .overlay(
                RoundedRectangle(cornerRadius: TideRadius.control, style: .continuous)
                    .strokeBorder(isSelected ? tide.primaryText : tide.border, lineWidth: 2)
            )
            .contentShape(RoundedRectangle(cornerRadius: TideRadius.control, style: .continuous))
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityLabel(Text(verbatim: loc(theme.label)))
        .accessibilityAddTraits(traits)
        .accessibilityIdentifier("sheet.theme.\(theme.rawValue)")
    }
}

/// A 28 pt disc of the theme's page colour; System shows half Light, half Dark.
private struct ReaderThemeSwatch: View {
    let theme: ReaderTheme

    private static let ringHex: UInt32 = 0x5C8088

    private var leftColor: Color {
        switch theme {
        case .system:
            return TidePalette.light.background
        case .light:
            return TidePalette.light.background
        case .dark:
            return TidePalette.dark.background
        case .sepia:
            return TidePalette.sepia.background
        }
    }

    private var rightColor: Color {
        switch theme {
        case .system:
            return TidePalette.dark.background
        case .light:
            return TidePalette.light.background
        case .dark:
            return TidePalette.dark.background
        case .sepia:
            return TidePalette.sepia.background
        }
    }

    private var fill: LinearGradient {
        let stops: [Gradient.Stop] = [
            Gradient.Stop(color: leftColor, location: 0),
            Gradient.Stop(color: leftColor, location: 0.5),
            Gradient.Stop(color: rightColor, location: 0.5),
            Gradient.Stop(color: rightColor, location: 1)
        ]
        return LinearGradient(stops: stops, startPoint: UnitPoint.leading, endPoint: UnitPoint.trailing)
    }

    var body: some View {
        Circle()
            .fill(fill)
            .frame(width: 28, height: 28)
            .overlay(Circle().strokeBorder(Color(hex: ReaderThemeSwatch.ringHex), lineWidth: 1))
            .environment(\.layoutDirection, LayoutDirection.leftToRight)
            .accessibilityHidden(true)
    }
}

// MARK: - Punctuation pauses and reset

private struct ReaderSheetPausesToggle: View {
    let isOn: Bool
    let onChange: (Bool) -> Void

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    private var binding: Binding<Bool> {
        let current: Bool = isOn
        let report: (Bool) -> Void = onChange
        return Binding<Bool>(
            get: { return current },
            set: { (newValue: Bool) in
                report(newValue)
            }
        )
    }

    var body: some View {
        Toggle(isOn: binding) {
            Text(verbatim: loc("Pause at punctuation"))
                .font(TideFont.label)
                .foregroundStyle(tide.primaryText)
        }
        .tint(tide.accentText)
        .frame(minHeight: TideLayout.touchMin)
        .accessibilityIdentifier("sheet.punctuationPauses")
    }
}

/// Hold-to-peek on/off, with a one-line explanation under it.
private struct ReaderSheetPeekToggle: View {
    let isOn: Bool
    let onChange: (Bool) -> Void

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    private var binding: Binding<Bool> {
        let current: Bool = isOn
        let report: (Bool) -> Void = onChange
        return Binding<Bool>(
            get: { return current },
            set: { (newValue: Bool) in report(newValue) }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle(isOn: binding) {
                Text(verbatim: loc("Peek at the full text"))
                    .font(TideFont.label)
                    .foregroundStyle(tide.primaryText)
            }
            .tint(tide.accentText)
            .frame(minHeight: TideLayout.touchMin)
            .accessibilityIdentifier("sheet.peek")
            Text(verbatim: loc("Hold the word to see the sentence around it."))
                .font(TideFont.meta)
                .foregroundStyle(tide.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct ReaderSheetResetButton: View {
    let action: () -> Void

    @Environment(Localization.self) private var loc

    var body: some View {
        Button(action: action) {
            Text(verbatim: loc("Reset to defaults"))
        }
        .buttonStyle(TideTextButtonStyle(underlined: true))
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier("sheet.reset")
    }
}
