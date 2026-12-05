// Typography.swift — Tide type styles (spec §3).
//
// Display styles use Fraunces when the font is registered with the app and the system serif
// (New York) otherwise. Fraunces is not bundled in this build; bundling it later (plus UIAppFonts)
// switches every display style over with no code change.
//
// UI styles are built on system text styles, so they follow Dynamic Type on their own.
// The reader word does NOT follow Dynamic Type: it has its own S / M / L setting.

import SwiftUI
import UIKit

enum TideFont {
    static let displayFamily: String = "Fraunces"

    /// True when a "Fraunces" family is registered (bundled and listed in UIAppFonts).
    static let hasBundledDisplayFont: Bool = UIFont.familyNames.contains(TideFont.displayFamily)

    // MARK: Display (serif)

    /// The display serif at an exact point size (no Dynamic Type scaling — pass a scaled size,
    /// or use `.tideDisplayFont(...)` / `TideHeadline`, which scale for you).
    static func display(_ size: CGFloat, weight: Font.Weight = .regular, italic: Bool = false) -> Font {
        let base: Font
        if hasBundledDisplayFont {
            base = Font.custom(displayFamily, fixedSize: size).weight(weight)
        } else {
            base = Font.system(size: size, weight: weight, design: .serif)
        }
        return italic ? base.italic() : base
    }

    /// `size` scaled for the current Dynamic Type setting, the way a font of `style` would scale.
    static func scaled(_ size: CGFloat, relativeTo style: UIFont.TextStyle) -> CGFloat {
        return UIFontMetrics(forTextStyle: style).scaledValue(for: size)
    }

    /// Display XL — 56, regular. Apply `.tracking(TideFont.displayXLTracking)` on the Text.
    static var displayXL: Font {
        return display(scaled(56, relativeTo: .largeTitle), weight: .regular)
    }

    /// Display L (screen titles) — 38, regular.
    static var displayL: Font {
        return display(scaled(38, relativeTo: .largeTitle), weight: .regular)
    }

    /// Section — 24, medium.
    static var section: Font {
        return display(scaled(24, relativeTo: .title2), weight: .medium)
    }

    /// Preview paragraph — 18, regular. Pair with `.lineSpacing(TideFont.previewLineSpacing)`.
    static var preview: Font {
        return display(scaled(18, relativeTo: .body), weight: .regular)
    }

    static let displayXLTracking: CGFloat = -0.03 * 56
    static let displayLTracking: CGFloat = -0.02 * 38
    static let previewLineSpacing: CGFloat = 6
    static let bodyLineSpacing: CGFloat = 4

    // MARK: Interface (SF Pro, Dynamic Type)

    /// Button — 17 semibold.
    static var button: Font {
        return Font.body.weight(.semibold)
    }

    /// Body — 16 regular.
    static var body: Font {
        return Font.callout
    }

    /// Label — 15 semibold.
    static var label: Font {
        return Font.subheadline.weight(.semibold)
    }

    /// Meta — 13 regular.
    static var meta: Font {
        return Font.footnote
    }

    /// Eyebrow — 12 semibold. Prefer `.tideEyebrow()`, which adds tracking, case and colour.
    static var eyebrow: Font {
        return Font.caption.weight(.semibold)
    }

    static let eyebrowTracking: CGFloat = 1.9

    // MARK: Reader (fixed sizes)

    static func readerWordSize(_ size: ReaderFontSize) -> CGFloat {
        switch size {
        case .small:
            return 40
        case .medium:
            return 50
        case .large:
            return 62
        }
    }

    /// Height of the word's line box (tokens: 58 / 72 / 86).
    static func readerWordLineHeight(_ size: ReaderFontSize) -> CGFloat {
        switch size {
        case .small:
            return 58
        case .medium:
            return 72
        case .large:
            return 86
        }
    }

    /// Reader word S / M / L — 40 / 50 / 62, medium.
    static func readerWord(_ size: ReaderFontSize) -> Font {
        return display(readerWordSize(size), weight: .medium)
    }

    static let readerGroupSize: CGFloat = 40
    static let readerGroupLineHeight: CGFloat = 48

    /// Reader group (2–5 words) — 40, medium.
    static var readerGroup: Font {
        return display(readerGroupSize, weight: .medium)
    }

    // MARK: UIKit twin (text measurement only)

    /// The UIKit font matching `display(size, weight:)`. Used to measure text, never to draw it.
    static func uiDisplay(_ size: CGFloat, weight: UIFont.Weight = .regular) -> UIFont {
        if hasBundledDisplayFont, let custom: UIFont = UIFont(name: displayFamily, size: size) {
            return custom
        }
        let system: UIFont = UIFont.systemFont(ofSize: size, weight: weight)
        if let descriptor: UIFontDescriptor = system.fontDescriptor.withDesign(.serif) {
            return UIFont(descriptor: descriptor, size: size)
        }
        return system
    }
}

// MARK: - Scaled display font modifier

private struct TideDisplayFontModifier: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight
    private let italic: Bool

    init(size: CGFloat, weight: Font.Weight, italic: Bool, relativeTo style: Font.TextStyle) {
        self._size = ScaledMetric(wrappedValue: size, relativeTo: style)
        self.weight = weight
        self.italic = italic
    }

    func body(content: Content) -> some View {
        return content.font(TideFont.display(size, weight: weight, italic: italic))
    }
}

private struct TideEyebrowModifier: ViewModifier {
    @Environment(\.tide) private var tide
    let color: Color?

    func body(content: Content) -> some View {
        return content
            .font(TideFont.eyebrow)
            .tracking(TideFont.eyebrowTracking)
            .textCase(.uppercase)
            .foregroundStyle(color ?? tide.accentText)
    }
}

extension View {
    /// The display serif at `size`, scaling live with Dynamic Type (unlike `TideFont.display`).
    func tideDisplayFont(
        _ size: CGFloat,
        weight: Font.Weight = .regular,
        italic: Bool = false,
        relativeTo style: Font.TextStyle = .largeTitle
    ) -> some View {
        return modifier(TideDisplayFontModifier(size: size, weight: weight, italic: italic, relativeTo: style))
    }

    /// Eyebrow: 12 semibold, tracking 1.9, uppercase, `accentText` (or `color`, e.g. Abyss on aqua).
    func tideEyebrow(color: Color? = nil) -> some View {
        return modifier(TideEyebrowModifier(color: color))
    }
}

// MARK: - Headline with an italic last word

/// A headline in the display serif whose LAST WORD is set in medium italics (spec §1 voice):
/// `TideHeadline("What will you read today?")`. Wraps naturally and scales with Dynamic Type.
struct TideHeadline: View {
    private let text: String
    private let baseSize: CGFloat
    private let color: Color?
    @ScaledMetric private var size: CGFloat
    @Environment(\.tide) private var tide

    init(_ text: String, size: CGFloat = 38, color: Color? = nil) {
        self.text = text
        self.baseSize = size
        self.color = color
        self._size = ScaledMetric(wrappedValue: size, relativeTo: .largeTitle)
    }

    var body: some View {
        composedText
            .tracking(trackingValue)
            .foregroundStyle(color ?? tide.primaryText)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(Text(verbatim: text))
            .accessibilityAddTraits(.isHeader)
    }

    private var trackingValue: CGFloat {
        return (baseSize >= 50 ? -0.03 : -0.02) * size
    }

    private var composedText: Text {
        let parts: (head: String, last: String) = TideHeadline.split(text)
        let head: Text = Text(verbatim: parts.head)
            .font(TideFont.display(size, weight: .regular, italic: false))
        let last: Text = Text(verbatim: parts.last)
            .font(TideFont.display(size, weight: .medium, italic: true))
        // Two Text values joined into one, so the line wraps as a single paragraph.
        return Text("\(head)\(last)")
    }

    /// Splits "What will you read today?" into ("What will you read ", "today?").
    /// A single word comes back as ("", word).
    nonisolated static func split(_ text: String) -> (head: String, last: String) {
        let trimmed: String = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let lastSpace: String.Index = trimmed.lastIndex(where: { (character: Character) -> Bool in
            return character == " " || character == "\n" || character == "\u{00A0}"
        }) else {
            return (head: "", last: trimmed)
        }
        let afterSpace: String.Index = trimmed.index(after: lastSpace)
        let head: String = String(trimmed[..<afterSpace])
        let last: String = String(trimmed[afterSpace...])
        return (head: head, last: last)
    }
}
