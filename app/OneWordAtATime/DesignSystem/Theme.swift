// Theme.swift — "Tide" design tokens as SwiftUI. Source of truth: docs/tokens.json.
//
// Usage:
//   RootView().tideTheme(preferences.theme)          // once, at the root
//   @Environment(\.tide) private var tide            // in any view
//   Text("Hello").foregroundStyle(tide.primaryText)

import SwiftUI
import UIKit

// MARK: - Colour from hex

extension Color {
    /// `Color(hex: 0x85CED1)`.
    init(hex: UInt32, opacity: Double = 1) {
        let red: Double = Double((hex >> 16) & 0xFF) / 255.0
        let green: Double = Double((hex >> 8) & 0xFF) / 255.0
        let blue: Double = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
    }

    /// `Color(hex: "#85CED1")` or `Color(hex: "85CED1")`. Anything unparseable becomes black.
    init(hex string: String) {
        self.init(hex: TideHex.parse(string) ?? 0x000000)
    }
}

extension UIColor {
    /// `UIColor(tideHex: 0x85CED1)`.
    convenience init(tideHex hex: UInt32, alpha: CGFloat = 1) {
        let red: CGFloat = CGFloat((hex >> 16) & 0xFF) / 255.0
        let green: CGFloat = CGFloat((hex >> 8) & 0xFF) / 255.0
        let blue: CGFloat = CGFloat(hex & 0xFF) / 255.0
        self.init(red: red, green: green, blue: blue, alpha: alpha)
    }
}

enum TideHex {
    /// Parses "#RRGGBB" / "RRGGBB" into 0xRRGGBB.
    static func parse(_ string: String) -> UInt32? {
        var cleaned: String = string.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") {
            cleaned.removeFirst()
        }
        guard cleaned.count == 6 else { return nil }
        return UInt32(cleaned, radix: 16)
    }
}

// MARK: - Brand constants (theme-independent)

enum TideBrand {
    static let aquaHex: UInt32 = 0x85CED1
    static let abyssHex: UInt32 = 0x082830
    static let foamHex: UInt32 = 0xF3FBFB

    /// PANTONE 14-4812 TCX Aqua Splash (screen approximation).
    static let aqua: Color = Color(hex: aquaHex)
    /// The ink. The only text colour allowed on aqua.
    static let abyss: Color = Color(hex: abyssHex)
    /// The page. Never used for text on aqua.
    static let foam: Color = Color(hex: foamHex)
}

// MARK: - Palette

/// The raw 0xRRGGBB values of one theme. Kept separately from `Color` so tests can check contrast.
struct TidePaletteHex: Equatable {
    let background: UInt32
    let surface: UInt32
    let surfaceElevated: UInt32
    let tint: UInt32
    let water: UInt32
    let waterDeep: UInt32
    let waterCrest: UInt32
    let primaryText: UInt32
    let secondaryText: UInt32
    let accentText: UInt32
    let actionFill: UInt32
    let onAction: UInt32
    let pivot: UInt32
    let border: UInt32
    let danger: UInt32
    /// Fill of a chosen wrong answer in the quiz.
    let missTint: UInt32
}

struct TidePalette: Equatable {
    enum Kind: String, Equatable {
        case light, dark, sepia
    }

    let kind: Kind
    let hex: TidePaletteHex

    /// Page ground.
    let background: Color
    /// Cards, sheets.
    let surface: Color
    /// Round buttons, tracks.
    let surfaceElevated: Color
    /// Tiles.
    let tint: Color
    /// Tide, hero blocks. Text on it is always `primaryText`, never Foam/white.
    let water: Color
    /// Second wave.
    let waterDeep: Color
    /// Light crest wave behind the surface.
    let waterCrest: Color
    let primaryText: Color
    let secondaryText: Color
    /// Eyebrows, values.
    let accentText: Color
    /// Primary button fill.
    let actionFill: Color
    /// Text/icons on `actionFill`.
    let onAction: Color
    /// Pivot letter and the speed marker only. Never body text.
    let pivot: Color
    let border: Color
    let danger: Color
    /// Fill of a chosen wrong answer in the quiz (soft coral; never colour-only — paired with an icon).
    let missTint: Color

    init(kind: Kind, hex: TidePaletteHex) {
        self.kind = kind
        self.hex = hex
        self.background = Color(hex: hex.background)
        self.surface = Color(hex: hex.surface)
        self.surfaceElevated = Color(hex: hex.surfaceElevated)
        self.tint = Color(hex: hex.tint)
        self.water = Color(hex: hex.water)
        self.waterDeep = Color(hex: hex.waterDeep)
        self.waterCrest = Color(hex: hex.waterCrest)
        self.primaryText = Color(hex: hex.primaryText)
        self.secondaryText = Color(hex: hex.secondaryText)
        self.accentText = Color(hex: hex.accentText)
        self.actionFill = Color(hex: hex.actionFill)
        self.onAction = Color(hex: hex.onAction)
        self.pivot = Color(hex: hex.pivot)
        self.border = Color(hex: hex.border)
        self.danger = Color(hex: hex.danger)
        self.missTint = Color(hex: hex.missTint)
    }

    var isDark: Bool {
        return kind == .dark
    }

    /// Plumb-line ticks and the filled part of the 4 pt progress line
    /// (ink in light and sepia, aqua in dark — see the "Reader themes" board).
    var line: Color {
        return isDark ? accentText : primaryText
    }

    /// Unfilled part of the 4 pt progress line.
    var lineTrack: Color {
        return primaryText.opacity(isDark ? 0.20 : 0.18)
    }

    // MARK: The three themes (docs/tokens.json)

    static let light: TidePalette = TidePalette(
        kind: .light,
        hex: TidePaletteHex(
            background: 0xF3FBFB, surface: 0xFFFFFF, surfaceElevated: 0xDDF1F2, tint: 0xBFE6E8,
            water: 0x85CED1, waterDeep: 0x6DC0C4, waterCrest: 0xBFE6E8,
            primaryText: 0x082830, secondaryText: 0x3F5F66, accentText: 0x1C6F76,
            actionFill: 0x082830, onAction: 0xF3FBFB, pivot: 0xD93A1E, border: 0xDDF1F2, danger: 0xB3261E,
            missTint: 0xFBE4DE
        )
    )

    static let dark: TidePalette = TidePalette(
        kind: .dark,
        hex: TidePaletteHex(
            background: 0x06191E, surface: 0x0B2A31, surfaceElevated: 0x103940, tint: 0x14505A,
            water: 0x14505A, waterDeep: 0x0B333B, waterCrest: 0x1C6F76,
            primaryText: 0xF3FBFB, secondaryText: 0xA9C7CB, accentText: 0x85CED1,
            actionFill: 0x85CED1, onAction: 0x082830, pivot: 0xFF7A5C, border: 0x14505A, danger: 0xFF8A80,
            missTint: 0x3A1A14
        )
    )

    static let sepia: TidePalette = TidePalette(
        kind: .sepia,
        hex: TidePaletteHex(
            background: 0xF5ECDD, surface: 0xFBF6EC, surfaceElevated: 0xEADFCB, tint: 0xBFE6E8,
            water: 0x85CED1, waterDeep: 0x6DC0C4, waterCrest: 0xBFE6E8,
            primaryText: 0x2A2118, secondaryText: 0x5E5142, accentText: 0x1C6F76,
            actionFill: 0x2A2118, onAction: 0xF5ECDD, pivot: 0xC2371C, border: 0xEADFCB, danger: 0xB3261E,
            missTint: 0xF3D9CC
        )
    )

    /// Maps the user's theme preference (and, for `.system`, the device appearance) to a palette.
    static func resolve(_ theme: ReaderTheme, scheme: ColorScheme) -> TidePalette {
        switch theme {
        case .system:
            return scheme == .dark ? TidePalette.dark : TidePalette.light
        case .light:
            return TidePalette.light
        case .dark:
            return TidePalette.dark
        case .sepia:
            return TidePalette.sepia
        }
    }

    /// The colour scheme to force for a theme; `nil` follows the system.
    static func preferredScheme(for theme: ReaderTheme) -> ColorScheme? {
        switch theme {
        case .system:
            return nil
        case .light:
            return ColorScheme.light
        case .dark:
            return ColorScheme.dark
        case .sepia:
            return ColorScheme.light
        }
    }
}

// MARK: - Environment

private struct TidePaletteKey: EnvironmentKey {
    static let defaultValue: TidePalette = TidePalette.light
}

extension EnvironmentValues {
    /// The resolved Tide palette. Injected by `.tideTheme(_:)`.
    var tide: TidePalette {
        get { return self[TidePaletteKey.self] }
        set { self[TidePaletteKey.self] = newValue }
    }
}

private struct TideThemeModifier: ViewModifier {
    let theme: ReaderTheme
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let palette: TidePalette = TidePalette.resolve(theme, scheme: colorScheme)
        return content
            .environment(\.tide, palette)
            .tint(palette.accentText)
            .preferredColorScheme(TidePalette.preferredScheme(for: theme))
    }
}

extension View {
    /// Root modifier: resolves the palette for `theme`, injects it into `\.tide`
    /// and forces the matching system appearance (light for Light and Sepia, dark for Dark).
    func tideTheme(_ theme: ReaderTheme) -> some View {
        return modifier(TideThemeModifier(theme: theme))
    }
}

// MARK: - Space, layout, radius

enum TideSpace {
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
    /// Horizontal screen margin.
    static let screenMargin: CGFloat = 24
}

enum TideLayout {
    static let touchMin: CGFloat = 44
    static let primaryButtonHeight: CGFloat = 58
    static let tabBarHeight: CGFloat = 64
    /// Distance from the bottom edge of the screen to the tab bar pill.
    static let tabBarBottomInset: CGFloat = 34
}

enum TideRadius {
    static let control: CGFloat = 18
    static let card: CGFloat = 24
    static let hero: CGFloat = 32
    static let sheet: CGFloat = 36
    static let pill: CGFloat = 999
}

/// Reader geometry (spec §6).
enum TideReaderMetrics {
    /// Pivot letter centre, as a fraction of the width.
    static let pivotX: CGFloat = 0.39
    /// Word line centre, as a fraction of the height.
    static let focalY: CGFloat = 0.34
    static let tickWidth: CGFloat = 2
    static let tickHeight: CGFloat = 26
    static let tickGap: CGFloat = 12
    static let tideTopAtStart: Double = 0.92
    static let tideTopAtEnd: Double = 0.42
}

// MARK: - Motion

enum TideMotion {
    /// The tide moving up once per group.
    static let tideRise: Animation = Animation.spring(response: 0.6, dampingFraction: 0.85)
    /// Reader controls fading in and out.
    static let controls: Animation = Animation.easeOut(duration: 0.25)
    static let controlsDuration: Double = 0.25
    static let sheet: Animation = Animation.spring(response: 0.45, dampingFraction: 0.9)
    static let press: Animation = Animation.easeOut(duration: 0.12)
    static let pressScale: CGFloat = 0.96
    /// Tab bar capsule sliding between tabs.
    static let tab: Animation = Animation.spring(response: 0.35, dampingFraction: 0.8)
    static let controlsAutoHideSeconds: Double = 3
}

// MARK: - Shadows

/// Only white cards (`card`) and floating elements (`floating`) carry a shadow.
enum TideShadow {
    static let color: Color = Color(hex: TideBrand.abyssHex)

    struct Card: ViewModifier {
        func body(content: Content) -> some View {
            // CSS 0 2 10 at 6 % Abyss. SwiftUI's radius is roughly half the CSS blur.
            return content.shadow(color: TideShadow.color.opacity(0.06), radius: 5, x: 0, y: 2)
        }
    }

    struct Floating: ViewModifier {
        func body(content: Content) -> some View {
            // CSS 0 12 28 at 30 % Abyss.
            return content.shadow(color: TideShadow.color.opacity(0.30), radius: 14, x: 0, y: 12)
        }
    }
}

extension View {
    func tideCardShadow() -> some View {
        return modifier(TideShadow.Card())
    }

    func tideFloatingShadow() -> some View {
        return modifier(TideShadow.Floating())
    }
}
