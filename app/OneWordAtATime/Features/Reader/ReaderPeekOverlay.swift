// ReaderPeekOverlay.swift — the "hold to peek" panel: the sentence(s) around the current word,
// shown over the one-word view while the finger is held down. The current group is emphasised; the
// surrounding words are dimmed. Non-interactive: lifting the finger (handled by the gesture layer)
// dismisses it.

import SwiftUI

struct ReaderPeekOverlay: View {
    let passage: PeekPassage
    let fontSize: ReaderFontSize

    @Environment(\.tide) private var tide

    var body: some View {
        ZStack {
            // Calm the tide and the single word behind a near-opaque wash of the page colour.
            tide.background
                .opacity(0.98)
                .ignoresSafeArea()
            ScrollView(.vertical, showsIndicators: false) {
                passageText
                    .font(font)
                    .lineSpacing(lineSpacing)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 560)
                    .padding(.horizontal, TideSpace.xl)
                    .padding(.vertical, TideSpace.xxl)
                    .frame(maxWidth: .infinity)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: Text

    private var passageText: Text {
        var result: Text = Text(verbatim: "")
        if passage.leadingEllipsis {
            result = Text(verbatim: "… ").foregroundStyle(tide.secondaryText)
        }
        let lastIndex: Int = passage.words.count - 1
        for (index, word) in passage.words.enumerated() {
            result = result + run(for: word)
            if index < lastIndex {
                let separator: String = word.breakAfter ? "\n\n" : " "
                result = result + Text(verbatim: separator)
            }
        }
        if passage.trailingEllipsis {
            result = result + Text(verbatim: " …").foregroundStyle(tide.secondaryText)
        }
        return result
    }

    private func run(for word: PeekPassage.Word) -> Text {
        if word.isCurrent {
            return Text(verbatim: word.text)
                .foregroundStyle(tide.primaryText)
                .fontWeight(.semibold)
        }
        return Text(verbatim: word.text)
            .foregroundStyle(tide.secondaryText)
    }

    // MARK: Metrics

    private var font: Font {
        let size: CGFloat
        switch fontSize {
        case .small: size = 20
        case .medium: size = 23
        case .large: size = 27
        }
        return Font.system(size: size, weight: .regular, design: .serif)
    }

    private var lineSpacing: CGFloat {
        switch fontSize {
        case .small: return 8
        case .medium: return 9
        case .large: return 10
        }
    }
}
