// PivotWordView.swift — the word on its plumb line (spec §6).
//
//   ReaderWordArea(words: engine.currentGroup, fontSize: prefs.fontSize)   // fills the reader
//
// One word: the pivot letter's centre is pinned at 39 % of the width, between two ticks, and never
// moves from word to word. Two to five words: a centred phrase on the same focal line, no pivot.
// The focal line is at 34 % of the height. Nothing here animates when the word changes, and the
// reader fonts do not follow Dynamic Type (the reader has its own S / M / L setting).

import SwiftUI
import UIKit

// MARK: - Pivot rule

enum Pivot {
    /// Arabic, Hebrew and other right-to-left words must stay in one piece: cut into three runs
    /// and laid out left to right, their letters lose their joins and come out in reverse order.
    static func canSplit(_ word: String) -> Bool {
        return !word.unicodeScalars.contains { (scalar: Unicode.Scalar) -> Bool in
            switch scalar.value {
            case 0x0590...0x08FF, 0xFB1D...0xFDFF, 0xFE70...0xFEFE:
                return true
            default:
                return false
            }
        }
    }

    /// Pivot index = 0, 1, 2, 3 for words of 1, 2–5, 6–9, 10+ characters.
    /// Counts Swift `Character`s (grapheme clusters); punctuation is part of the word.
    static func index(for word: String) -> Int {
        let count: Int = word.count
        if count <= 1 {
            return 0
        }
        if count <= 5 {
            return 1
        }
        if count <= 9 {
            return 2
        }
        return 3
    }

    /// The word cut into the run before the pivot, the pivot character and the run after it.
    static func split(_ word: String) -> (prefix: String, pivot: String, suffix: String) {
        let characters: [Character] = Array(word)
        guard !characters.isEmpty else {
            return (prefix: "", pivot: "", suffix: "")
        }
        let pivotIndex: Int = min(index(for: word), characters.count - 1)
        let prefix: String = String(characters[..<pivotIndex])
        let pivot: String = String(characters[pivotIndex])
        let suffix: String = String(characters[(pivotIndex + 1)...])
        return (prefix: prefix, pivot: pivot, suffix: suffix)
    }
}

// MARK: - Layout that pins the pivot

/// Places exactly three subviews — prefix, pivot, suffix — on one baseline so that the pivot
/// subview's horizontal centre is at `bounds.minX + pivotFraction × bounds.width`.
/// The prefix grows to the left of the pivot, the suffix to the right.
struct PivotLayout: Layout {
    var pivotFraction: CGFloat = TideReaderMetrics.pivotX

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        var totalWidth: CGFloat = 0
        var maxHeight: CGFloat = 0
        for subview in subviews {
            let size: CGSize = subview.sizeThatFits(ProposedViewSize.unspecified)
            totalWidth += size.width
            maxHeight = max(maxHeight, size.height)
        }
        let width: CGFloat = proposal.width ?? totalWidth
        return CGSize(width: width, height: maxHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 3 else {
            // Not the expected three runs: fall back to a plain leading row rather than misplace them.
            var x: CGFloat = bounds.minX
            for subview in subviews {
                let size: CGSize = subview.sizeThatFits(ProposedViewSize.unspecified)
                subview.place(
                    at: CGPoint(x: x, y: bounds.minY),
                    anchor: UnitPoint.topLeading,
                    proposal: ProposedViewSize(width: size.width, height: size.height)
                )
                x += size.width
            }
            return
        }

        let prefixView: LayoutSubview = subviews[0]
        let pivotView: LayoutSubview = subviews[1]
        let suffixView: LayoutSubview = subviews[2]

        let prefixDimensions: ViewDimensions = prefixView.dimensions(in: ProposedViewSize.unspecified)
        let pivotDimensions: ViewDimensions = pivotView.dimensions(in: ProposedViewSize.unspecified)
        let suffixDimensions: ViewDimensions = suffixView.dimensions(in: ProposedViewSize.unspecified)

        let prefixBaseline: CGFloat = prefixDimensions[VerticalAlignment.firstTextBaseline]
        let pivotBaseline: CGFloat = pivotDimensions[VerticalAlignment.firstTextBaseline]
        let suffixBaseline: CGFloat = suffixDimensions[VerticalAlignment.firstTextBaseline]

        // Centre the pivot run vertically; hang the other two from its baseline.
        let pivotTop: CGFloat = bounds.midY - pivotDimensions.height / 2
        let baselineY: CGFloat = pivotTop + pivotBaseline

        let pivotCentreX: CGFloat = bounds.minX + pivotFraction * bounds.width
        let pivotLeft: CGFloat = pivotCentreX - pivotDimensions.width / 2
        let pivotRight: CGFloat = pivotCentreX + pivotDimensions.width / 2

        pivotView.place(
            at: CGPoint(x: pivotLeft, y: pivotTop),
            anchor: UnitPoint.topLeading,
            proposal: ProposedViewSize(width: pivotDimensions.width, height: pivotDimensions.height)
        )
        prefixView.place(
            at: CGPoint(x: pivotLeft - prefixDimensions.width, y: baselineY - prefixBaseline),
            anchor: UnitPoint.topLeading,
            proposal: ProposedViewSize(width: prefixDimensions.width, height: prefixDimensions.height)
        )
        suffixView.place(
            at: CGPoint(x: pivotRight, y: baselineY - suffixBaseline),
            anchor: UnitPoint.topLeading,
            proposal: ProposedViewSize(width: suffixDimensions.width, height: suffixDimensions.height)
        )
    }
}

// MARK: - Fitting long words

enum PivotFit {
    /// The smallest scale a very long word may shrink to: enough for `Tokenizer.maxTokenCharacters`
    /// letters at the largest reader size on a 375 pt wide iPhone.
    static let minimumScale: CGFloat = 0.25

    /// The font size at which `word` fits `width` with its pivot centre at `pivotFraction`:
    /// `baseSize` for ordinary words, less for long ones: a word cut off at the edge is unreadable.
    static func fontSize(
        for word: String,
        baseSize: CGFloat,
        width: CGFloat,
        pivotFraction: CGFloat = TideReaderMetrics.pivotX,
        margin: CGFloat = 8
    ) -> CGFloat {
        guard width > 0, !word.isEmpty else { return baseSize }

        let parts: (prefix: String, pivot: String, suffix: String) = Pivot.split(word)
        let font: UIFont = TideFont.uiDisplay(baseSize, weight: .medium)
        let prefixWidth: CGFloat = measure(parts.prefix, font: font)
        let pivotWidth: CGFloat = measure(parts.pivot, font: font)
        let suffixWidth: CGFloat = measure(parts.suffix, font: font)

        let neededLeft: CGFloat = prefixWidth + pivotWidth / 2
        let neededRight: CGFloat = suffixWidth + pivotWidth / 2
        let availableLeft: CGFloat = max(width * pivotFraction - margin, 1)
        let availableRight: CGFloat = max(width * (1 - pivotFraction) - margin, 1)

        var scale: CGFloat = 1
        if neededLeft > availableLeft {
            scale = min(scale, availableLeft / neededLeft)
        }
        if neededRight > availableRight {
            scale = min(scale, availableRight / neededRight)
        }
        if scale < 1 {
            // A hair of safety: SwiftUI and UIKit measure text almost, not exactly, alike.
            scale *= 0.98
        }
        scale = max(scale, minimumScale)
        return (baseSize * scale).rounded(.down)
    }

    private static func measure(_ text: String, font: UIFont) -> CGFloat {
        if text.isEmpty {
            return 0
        }
        let attributes: [NSAttributedString.Key: Any] = [NSAttributedString.Key.font: font]
        let size: CGSize = (text as NSString).size(withAttributes: attributes)
        return ceil(size.width)
    }
}

// MARK: - One word

/// A single word with its coral pivot letter between two ticks.
/// Give it the full reader width; its height is the line box plus both ticks.
struct PivotWordView: View {
    private let word: String
    private let fontSize: ReaderFontSize

    init(word: String, fontSize: ReaderFontSize) {
        self.word = word
        self.fontSize = fontSize
    }

    /// Total height: tick + gap + line box + gap + tick.
    nonisolated static func height(for fontSize: ReaderFontSize) -> CGFloat {
        let tick: CGFloat = TideReaderMetrics.tickHeight + TideReaderMetrics.tickGap
        return TideFont.readerWordLineHeight(fontSize) + tick * 2
    }

    var body: some View {
        GeometryReader { proxy in
            PivotWordStack(
                word: word,
                pointSize: PivotFit.fontSize(
                    for: word,
                    baseSize: TideFont.readerWordSize(fontSize),
                    width: proxy.size.width
                ),
                lineHeight: TideFont.readerWordLineHeight(fontSize),
                width: proxy.size.width
            )
        }
        .frame(height: PivotWordView.height(for: fontSize))
        .transaction { (transaction: inout Transaction) -> Void in
            transaction.animation = nil
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: word))
    }
}

/// Tick, word line, tick.
private struct PivotWordStack: View {
    let word: String
    let pointSize: CGFloat
    let lineHeight: CGFloat
    let width: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: TideReaderMetrics.tickGap) {
            PivotTick(width: width)
            PivotWordLine(word: word, pointSize: pointSize)
                .frame(width: width, height: lineHeight)
            PivotTick(width: width)
        }
        .frame(width: width, alignment: .leading)
    }
}

/// The three runs of the word, placed by `PivotLayout`.
private struct PivotWordLine: View {
    let word: String
    let pointSize: CGFloat

    @Environment(\.tide) private var tide

    var body: some View {
        let parts: (prefix: String, pivot: String, suffix: String) = Pivot.split(word)
        let font: Font = TideFont.display(pointSize, weight: .medium)
        let layout: PivotLayout = PivotLayout()
        return layout {
            Text(verbatim: parts.prefix)
                .foregroundStyle(tide.primaryText)
            Text(verbatim: parts.pivot)
                .foregroundStyle(tide.pivot)
            Text(verbatim: parts.suffix)
                .foregroundStyle(tide.primaryText)
        }
        .font(font)
        .lineLimit(1)
        .fixedSize(horizontal: false, vertical: true)
        .environment(\.layoutDirection, LayoutDirection.leftToRight)
    }
}

/// One 2 × 26 pt tick centred on the plumb line (39 % of the width).
private struct PivotTick: View {
    let width: CGFloat

    @Environment(\.tide) private var tide

    var body: some View {
        let centre: CGFloat = width * TideReaderMetrics.pivotX
        let leading: CGFloat = max(centre - TideReaderMetrics.tickWidth / 2, 0)
        return Capsule()
            .fill(tide.line)
            .frame(width: TideReaderMetrics.tickWidth, height: TideReaderMetrics.tickHeight)
            .padding(.leading, leading)
            .frame(width: width, alignment: .leading)
            .accessibilityHidden(true)
    }
}

// MARK: - Two to five words

/// A phrase of 2–5 words: no pivot, no ticks, centred, 40 pt medium, at most three lines
/// (more at accessibility Dynamic Type sizes). The spec fixes the group size at 40 for every
/// `fontSize`. Also shows a single right-to-left word, which has no pivot.
struct WordGroupView: View {
    private let words: [String]
    private let fontSize: ReaderFontSize

    @Environment(\.tide) private var tide
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// A single word that cannot carry a pivot keeps the reader's own S / M / L size.
    private var font: Font {
        return words.count == 1 ? TideFont.readerWord(fontSize) : TideFont.readerGroup
    }

    init(words: [String], fontSize: ReaderFontSize) {
        self.words = words
        self.fontSize = fontSize
    }

    private var phrase: String {
        return words.joined(separator: " ")
    }

    private var lineLimit: Int? {
        return dynamicTypeSize.isAccessibilitySize ? nil : 3
    }

    var body: some View {
        Text(verbatim: phrase)
            .font(font)
            .lineSpacing(0)
            .multilineTextAlignment(.center)
            .lineLimit(lineLimit)
            .minimumScaleFactor(0.35)
            .foregroundStyle(tide.primaryText)
            .padding(.horizontal, TideSpace.screenMargin)
            .frame(maxWidth: .infinity)
            .transaction { (transaction: inout Transaction) -> Void in
                transaction.animation = nil
            }
    }
}

// MARK: - The reader's word area

/// Picks `PivotWordView` (one word) or `WordGroupView` (two or more) and centres it on the
/// focal line: 34 % of the available height. Give it the whole reader area.
struct ReaderWordArea: View {
    private let words: [String]
    private let fontSize: ReaderFontSize

    init(words: [String], fontSize: ReaderFontSize) {
        self.words = words
        self.fontSize = fontSize
    }

    var body: some View {
        GeometryReader { proxy in
            ReaderWordContent(words: words, fontSize: fontSize)
                .frame(width: proxy.size.width)
                .position(
                    x: proxy.size.width / 2,
                    y: proxy.size.height * TideReaderMetrics.focalY
                )
        }
    }
}

private struct ReaderWordContent: View {
    let words: [String]
    let fontSize: ReaderFontSize

    var body: some View {
        Group {
            if words.isEmpty {
                Color.clear
                    .frame(height: 1)
            } else if words.count == 1 && Pivot.canSplit(words[0]) {
                PivotWordView(word: words[0], fontSize: fontSize)
            } else {
                WordGroupView(words: words, fontSize: fontSize)
            }
        }
    }
}
