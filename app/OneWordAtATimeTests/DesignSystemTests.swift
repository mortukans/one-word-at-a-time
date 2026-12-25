import XCTest
import SwiftUI
import UIKit
@testable import OneWordAtATime

final class DesignSystemTests: XCTestCase {

    // MARK: Pivot rule (spec §6)

    func testPivotIndexByLength() {
        XCTAssertEqual(Pivot.index(for: ""), 0)
        XCTAssertEqual(Pivot.index(for: "a"), 0)
        XCTAssertEqual(Pivot.index(for: "be"), 1)
        XCTAssertEqual(Pivot.index(for: "train"), 1)
        XCTAssertEqual(Pivot.index(for: "little"), 2)
        XCTAssertEqual(Pivot.index(for: "platforms"), 2)
        XCTAssertEqual(Pivot.index(for: "unexpected"), 3)
        XCTAssertEqual(Pivot.index(for: "philosophically"), 3)

        XCTAssertEqual("be".count, 2)
        XCTAssertEqual("train".count, 5)
        XCTAssertEqual("little".count, 6)
        XCTAssertEqual("platforms".count, 9)
        XCTAssertEqual("unexpected".count, 10)
        XCTAssertEqual("philosophically".count, 15)
    }

    func testPivotCountsCharactersNotCodeUnits() {
        // One family emoji is a single Character, however many scalars it is made of.
        XCTAssertEqual(Pivot.index(for: "👨‍👩‍👧"), 0)
        XCTAssertEqual(Pivot.index(for: "😀😀"), 1)
        // Five Characters, written with combining accents (seven scalars): still the 2–5 bucket.
        let decomposed: String = "e\u{0301}te\u{0301}s!"
        XCTAssertEqual(decomposed.count, 5)
        XCTAssertEqual(Pivot.index(for: decomposed), 1)
        // Seven Characters with precomposed accents.
        XCTAssertEqual(Pivot.index(for: "naïveté"), 2)
        // Punctuation is part of the word: "home." has five Characters, "matches," has eight.
        XCTAssertEqual(Pivot.index(for: "home."), 1)
        XCTAssertEqual(Pivot.index(for: "matches,"), 2)
    }

    func testPivotSplit() {
        let between = Pivot.split("between")
        XCTAssertEqual(between.prefix, "be")
        XCTAssertEqual(between.pivot, "t")
        XCTAssertEqual(between.suffix, "ween")

        let single = Pivot.split("I")
        XCTAssertEqual(single.prefix, "")
        XCTAssertEqual(single.pivot, "I")
        XCTAssertEqual(single.suffix, "")

        let empty = Pivot.split("")
        XCTAssertEqual(empty.prefix + empty.pivot + empty.suffix, "")

        let accented = Pivot.split("e\u{0301}te\u{0301}")
        XCTAssertEqual(accented.prefix, "e\u{0301}")
        XCTAssertEqual(accented.pivot, "t")
        XCTAssertEqual(accented.suffix, "e\u{0301}")
    }

    // MARK: Palette

    func testPaletteResolveForEveryThemeAndScheme() {
        XCTAssertEqual(TidePalette.resolve(.system, scheme: .light), TidePalette.light)
        XCTAssertEqual(TidePalette.resolve(.system, scheme: .dark), TidePalette.dark)
        XCTAssertEqual(TidePalette.resolve(.light, scheme: .light), TidePalette.light)
        XCTAssertEqual(TidePalette.resolve(.light, scheme: .dark), TidePalette.light)
        XCTAssertEqual(TidePalette.resolve(.dark, scheme: .light), TidePalette.dark)
        XCTAssertEqual(TidePalette.resolve(.dark, scheme: .dark), TidePalette.dark)
        XCTAssertEqual(TidePalette.resolve(.sepia, scheme: .light), TidePalette.sepia)
        XCTAssertEqual(TidePalette.resolve(.sepia, scheme: .dark), TidePalette.sepia)

        XCTAssertEqual(TidePalette.light.kind, TidePalette.Kind.light)
        XCTAssertEqual(TidePalette.dark.kind, TidePalette.Kind.dark)
        XCTAssertEqual(TidePalette.sepia.kind, TidePalette.Kind.sepia)
        XCTAssertNotEqual(TidePalette.light, TidePalette.sepia)
    }

    func testPreferredSchemePerTheme() {
        XCTAssertNil(TidePalette.preferredScheme(for: .system))
        XCTAssertEqual(TidePalette.preferredScheme(for: .light), ColorScheme.light)
        XCTAssertEqual(TidePalette.preferredScheme(for: .sepia), ColorScheme.light)
        XCTAssertEqual(TidePalette.preferredScheme(for: .dark), ColorScheme.dark)
    }

    func testPaletteMatchesTokens() {
        XCTAssertEqual(TidePalette.light.hex.water, 0x85CED1)
        XCTAssertEqual(TidePalette.light.hex.background, 0xF3FBFB)
        XCTAssertEqual(TidePalette.light.hex.primaryText, 0x082830)
        XCTAssertEqual(TidePalette.light.hex.pivot, 0xD93A1E)
        XCTAssertEqual(TidePalette.dark.hex.background, 0x06191E)
        XCTAssertEqual(TidePalette.dark.hex.actionFill, 0x85CED1)
        XCTAssertEqual(TidePalette.dark.hex.onAction, 0x082830)
        XCTAssertEqual(TidePalette.dark.hex.pivot, 0xFF7A5C)
        XCTAssertEqual(TidePalette.sepia.hex.background, 0xF5ECDD)
        XCTAssertEqual(TidePalette.sepia.hex.primaryText, 0x2A2118)
        XCTAssertEqual(TidePalette.sepia.hex.pivot, 0xC2371C)
    }

    func testHexParsing() {
        XCTAssertEqual(TideHex.parse("#85CED1"), 0x85CED1)
        XCTAssertEqual(TideHex.parse("85ced1"), 0x85CED1)
        XCTAssertNil(TideHex.parse("#FFF"))
        XCTAssertNil(TideHex.parse("not a colour"))
    }

    // MARK: Contrast (spec §2, §8)

    /// WCAG 2.x relative luminance of 0xRRGGBB.
    private func luminance(_ hex: UInt32) -> Double {
        func channel(_ value: UInt32) -> Double {
            let c: Double = Double(value) / 255.0
            return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        let r: Double = channel((hex >> 16) & 0xFF)
        let g: Double = channel((hex >> 8) & 0xFF)
        let b: Double = channel(hex & 0xFF)
        return 0.2126 * r + 0.7152 * g + 0.0722 * b
    }

    /// WCAG contrast ratio, 1...21.
    private func contrast(_ first: UInt32, _ second: UInt32) -> Double {
        let a: Double = luminance(first)
        let b: Double = luminance(second)
        let lighter: Double = max(a, b)
        let darker: Double = min(a, b)
        return (lighter + 0.05) / (darker + 0.05)
    }

    func testContrastHelper() {
        XCTAssertEqual(contrast(0x000000, 0xFFFFFF), 21.0, accuracy: 0.01)
        XCTAssertEqual(contrast(0x777777, 0x777777), 1.0, accuracy: 0.0001)
    }

    func testBodyTextPairsMeetAA() {
        let palettes: [(name: String, palette: TidePalette)] = [
            (name: "light", palette: TidePalette.light),
            (name: "dark", palette: TidePalette.dark),
            (name: "sepia", palette: TidePalette.sepia)
        ]
        for entry in palettes {
            let hex: TidePaletteHex = entry.palette.hex
            let pairs: [(label: String, text: UInt32, ground: UInt32)] = [
                (label: "primaryText/background", text: hex.primaryText, ground: hex.background),
                (label: "primaryText/surface", text: hex.primaryText, ground: hex.surface),
                (label: "primaryText/surfaceElevated", text: hex.primaryText, ground: hex.surfaceElevated),
                (label: "primaryText/tint", text: hex.primaryText, ground: hex.tint),
                (label: "primaryText/water", text: hex.primaryText, ground: hex.water),
                (label: "secondaryText/background", text: hex.secondaryText, ground: hex.background),
                (label: "secondaryText/surface", text: hex.secondaryText, ground: hex.surface),
                (label: "accentText/background", text: hex.accentText, ground: hex.background),
                (label: "accentText/surface", text: hex.accentText, ground: hex.surface),
                (label: "onAction/actionFill", text: hex.onAction, ground: hex.actionFill)
            ]
            for pair in pairs {
                let ratio: Double = contrast(pair.text, pair.ground)
                XCTAssertGreaterThanOrEqual(
                    ratio, 4.5,
                    "\(entry.name) \(pair.label) is \(String(format: "%.2f", ratio)):1"
                )
            }
        }
    }

    func testLargeReaderGlyphsMeetThreeToOne() {
        for palette in [TidePalette.light, TidePalette.dark, TidePalette.sepia] {
            let ratio: Double = contrast(palette.hex.pivot, palette.hex.background)
            XCTAssertGreaterThanOrEqual(ratio, 3.0, "\(palette.kind.rawValue) pivot/background")
        }
    }

    func testFoamOnAquaIsRejectedAndAbyssOnAquaIsFine() {
        // The rule behind "never Foam/white text on Aqua Splash".
        XCTAssertLessThan(contrast(TideBrand.foamHex, TideBrand.aquaHex), 3.0)
        XCTAssertGreaterThanOrEqual(contrast(TideBrand.abyssHex, TideBrand.aquaHex), 7.0)
    }

    // MARK: Tide maths

    func testSurfaceFraction() {
        XCTAssertEqual(TideView.surfaceFraction(progress: 0), 0.92, accuracy: 0.0001)
        XCTAssertEqual(TideView.surfaceFraction(progress: 1), 0.42, accuracy: 0.0001)
        XCTAssertEqual(TideView.surfaceFraction(progress: 0.5), 0.67, accuracy: 0.0001)
        XCTAssertEqual(TideView.surfaceFraction(progress: -3), 0.92, accuracy: 0.0001)
        XCTAssertEqual(TideView.surfaceFraction(progress: 7), 0.42, accuracy: 0.0001)
        XCTAssertEqual(TideView.surfaceFraction(progress: Double.nan), 0.92, accuracy: 0.0001)
    }

    func testWaveSpeedClamp() {
        XCTAssertEqual(TideView.waveSpeed(wpm: 250), 1.0, accuracy: 0.0001)
        XCTAssertEqual(TideView.waveSpeed(wpm: 100), 0.5, accuracy: 0.0001)
        XCTAssertEqual(TideView.waveSpeed(wpm: 500), 2.0, accuracy: 0.0001)
        XCTAssertEqual(TideView.waveSpeed(wpm: 900), 2.5, accuracy: 0.0001)
    }

    // MARK: Type helpers

    func testHeadlineSplitsOffTheLastWord() {
        let question = TideHeadline.split("What will you read today?")
        XCTAssertEqual(question.head, "What will you read ")
        XCTAssertEqual(question.last, "today?")

        let single = TideHeadline.split("Welcome")
        XCTAssertEqual(single.head, "")
        XCTAssertEqual(single.last, "Welcome")

        let padded = TideHeadline.split("  Your library  ")
        XCTAssertEqual(padded.head, "Your ")
        XCTAssertEqual(padded.last, "library")
    }

    func testReaderSizes() {
        XCTAssertEqual(TideFont.readerWordSize(.small), 40)
        XCTAssertEqual(TideFont.readerWordSize(.medium), 50)
        XCTAssertEqual(TideFont.readerWordSize(.large), 62)
        XCTAssertEqual(TideFont.readerGroupSize, 40)
    }

    func testLongestTokenFitsTheNarrowestPhoneAtEverySize() {
        for size in ReaderFontSize.allCases {
            for word in ["pretpulksteņrādītājvirziens", "Donaudampfschifffahrtsgesellsc"] {
                let points = PivotFit.fontSize(for: word, baseSize: TideFont.readerWordSize(size), width: 375)
                let suffix = Pivot.split(word).suffix as NSString
                let width = suffix.size(withAttributes: [.font: TideFont.uiDisplay(points, weight: .medium)]).width
                XCTAssertLessThan(width, 375 * (1 - TideReaderMetrics.pivotX), "\(word) at \(size)")
            }
        }
    }

    func testRightToLeftWordsAreNotCutAtThePivot() {
        XCTAssertFalse(Pivot.canSplit("مرحبا"))
        XCTAssertFalse(Pivot.canSplit("שלום"))
        XCTAssertTrue(Pivot.canSplit("vējiņi"))
        XCTAssertTrue(Pivot.canSplit("天气"))
    }

    func testLongWordsShrinkButStayAboveTheMinimum() {
        let base: CGFloat = 50
        let short: CGFloat = PivotFit.fontSize(for: "between", baseSize: base, width: 390)
        XCTAssertEqual(short, base)

        let long: CGFloat = PivotFit.fontSize(
            for: "pneumonoultramicroscopicsilicovolcanoconiosis",
            baseSize: base,
            width: 390
        )
        XCTAssertLessThan(long, base)
        XCTAssertGreaterThanOrEqual(long, base * PivotFit.minimumScale)
    }

    func testProgressPercentNeverShowsZeroOrHundredWhilePartRead() {
        XCTAssertEqual(ProgressRowStatus.percent(for: 0.001), 1)
        XCTAssertEqual(ProgressRowStatus.percent(for: 0.42), 42)
        XCTAssertEqual(ProgressRowStatus.percent(for: 0.999), 99)
    }

    // MARK: Tabs

    func testTabsAreTheThreeDestinations() {
        XCTAssertEqual(AppTab.allCases, [AppTab.discover, AppTab.library, AppTab.settings])
        for tab in AppTab.allCases {
            XCTAssertFalse(tab.title.isEmpty)
            XCTAssertFalse(tab.systemImage.isEmpty)
        }
    }

    // MARK: Lottie

    func testEveryLottieFileIsBundled() {
        let expected: Set<String> = [
            "splash_drop", "wave_loop", "play_pause", "ripple_tap",
            "swipe_hint", "bookmark_splash", "paper_boat", "tide_complete"
        ]
        XCTAssertEqual(TideLottie.allCases.count, 8)
        XCTAssertEqual(Set(TideLottie.allCases.map { $0.rawValue }), expected)
        for animation in TideLottie.allCases {
            XCTAssertNotNil(
                Bundle.main.url(forResource: animation.rawValue, withExtension: "json"),
                "\(animation.rawValue).json missing from the app bundle"
            )
        }
    }
}
