// TideButtons.swift — button styles, the round icon button and the chip.
//
//   Button("Start reading") { … }.buttonStyle(TidePrimaryButtonStyle())
//   Button("Not now") { … }.buttonStyle(TideSecondaryButtonStyle())
//   Button("Restart") { … }.buttonStyle(TideTextButtonStyle())
//   TideRoundIconButton(systemName: "magnifyingglass", label: "Search") { … }
//   TideChip(text: "Featured", kind: .solid)

import SwiftUI

// MARK: - Primary

/// 58 pt high, full width, capsule, `actionFill` with `onAction` text. Press scale 0.96.
struct TidePrimaryButtonStyle: ButtonStyle {
    /// `false` hugs the label instead of filling the width.
    var fullWidth: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        return TideFilledButtonBody(
            configuration: configuration,
            isPrimary: true,
            fullWidth: fullWidth
        )
    }
}

// MARK: - Secondary

/// Same shape as the primary button, `surfaceElevated` fill with `primaryText`.
struct TideSecondaryButtonStyle: ButtonStyle {
    var fullWidth: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        return TideFilledButtonBody(
            configuration: configuration,
            isPrimary: false,
            fullWidth: fullWidth
        )
    }
}

private struct TideFilledButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let isPrimary: Bool
    let fullWidth: Bool

    @Environment(\.tide) private var tide
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .font(TideFont.button)
            .multilineTextAlignment(.center)
            .foregroundStyle(isPrimary ? tide.onAction : tide.primaryText)
            .padding(.horizontal, fullWidth ? TideSpace.xl : TideSpace.xxl)
            .padding(.vertical, TideSpace.s)
            .frame(maxWidth: fullWidth ? CGFloat.infinity : nil, minHeight: TideLayout.primaryButtonHeight)
            .background(Capsule().fill(isPrimary ? tide.actionFill : tide.surfaceElevated))
            .contentShape(Capsule())
            .opacity(isEnabled ? 1.0 : 0.45)
            .scaleEffect(configuration.isPressed ? TideMotion.pressScale : 1.0)
            .animation(TideMotion.press, value: configuration.isPressed)
    }
}

// MARK: - Text

/// A plain text button: label font, `accentText`, 44 pt minimum height.
/// `underlined: true` gives the "Restart" / "Read from beginning" look in `primaryText`.
struct TideTextButtonStyle: ButtonStyle {
    var underlined: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        return TideTextButtonBody(configuration: configuration, underlined: underlined)
    }
}

private struct TideTextButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let underlined: Bool

    @Environment(\.tide) private var tide
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .font(TideFont.label)
            .underline(underlined)
            .foregroundStyle(underlined ? tide.primaryText : tide.accentText)
            .frame(minWidth: TideLayout.touchMin, minHeight: TideLayout.touchMin)
            .contentShape(Rectangle())
            .opacity(opacity)
    }

    private var opacity: Double {
        if !isEnabled {
            return 0.45
        }
        return configuration.isPressed ? 0.6 : 1.0
    }
}

extension ButtonStyle where Self == TidePrimaryButtonStyle {
    static var tidePrimary: TidePrimaryButtonStyle { return TidePrimaryButtonStyle() }
}

extension ButtonStyle where Self == TideSecondaryButtonStyle {
    static var tideSecondary: TideSecondaryButtonStyle { return TideSecondaryButtonStyle() }
}

extension ButtonStyle where Self == TideTextButtonStyle {
    static var tideText: TideTextButtonStyle { return TideTextButtonStyle() }
}

// MARK: - Round icon button

/// A circular icon button (`surfaceElevated`), at least 44 pt, with a spoken label.
struct TideRoundIconButton: View {
    private let systemName: String
    private let label: String
    private let size: CGFloat
    private let action: () -> Void

    init(systemName: String, label: String, size: CGFloat = 44, action: @escaping () -> Void) {
        self.systemName = systemName
        self.label = label
        self.size = max(size, TideLayout.touchMin)
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            TideRoundIconFace(systemName: systemName, size: size)
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityLabel(Text(verbatim: label))
    }
}

private struct TideRoundIconFace: View {
    let systemName: String
    let size: CGFloat
    @Environment(\.tide) private var tide

    var body: some View {
        Image(systemName: systemName)
            .font(Font.system(size: size * 0.4, weight: .semibold))
            .foregroundStyle(tide.primaryText)
            .frame(width: size, height: size)
            .background(Circle().fill(tide.surfaceElevated))
            .contentShape(Circle())
    }
}

/// Press feedback only (scale 0.96 in 120 ms); the label draws itself.
struct TidePressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        return configuration.label
            .scaleEffect(configuration.isPressed ? TideMotion.pressScale : 1.0)
            .animation(TideMotion.press, value: configuration.isPressed)
    }
}

// MARK: - Chip

/// A small non-interactive capsule label ("Featured", "Short story · 4 min").
struct TideChip: View {
    enum Kind {
        /// `surfaceElevated` with `primaryText` — on page or card grounds.
        case soft
        /// `actionFill` with `onAction` — the emphasised chip.
        case solid
        /// Translucent page colour with `primaryText` — on water / hero blocks.
        case onWater
        /// `water` with `primaryText` — a category tag on the page ground.
        case water
    }

    private let text: String
    private let systemImage: String?
    private let kind: Kind
    @Environment(\.tide) private var tide

    init(text: String, systemImage: String? = nil, kind: Kind = .soft) {
        self.text = text
        self.systemImage = systemImage
        self.kind = kind
    }

    var body: some View {
        HStack(spacing: 6) {
            if let systemImage: String = systemImage {
                Image(systemName: systemImage)
                    .accessibilityHidden(true)
            }
            Text(verbatim: text)
                .lineLimit(1)
        }
        .font(TideFont.eyebrow)
        .foregroundStyle(foreground)
        .padding(.horizontal, TideSpace.m)
        .padding(.vertical, 6)
        .background(Capsule().fill(fill))
    }

    private var foreground: Color {
        switch kind {
        case .soft:
            return tide.primaryText
        case .solid:
            return tide.onAction
        case .onWater:
            return tide.primaryText
        case .water:
            return tide.primaryText
        }
    }

    private var fill: Color {
        switch kind {
        case .soft:
            return tide.surfaceElevated
        case .solid:
            return tide.actionFill
        case .onWater:
            return tide.background.opacity(0.6)
        case .water:
            return tide.water
        }
    }
}
