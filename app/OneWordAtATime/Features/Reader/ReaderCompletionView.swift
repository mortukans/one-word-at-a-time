// ReaderCompletionView.swift — "The end. For now." (board "S06 Completion").
//
// Full water, `tide_complete` (0–120 once, then 120–180 looping), the headline, the piece's
// title, the reading time when it is worth showing, and two ways out. Nothing loops the text.

import SwiftUI

struct ReaderCompletionView: View {
    let title: String
    /// "Read in 3 min 20 s"; nil hides the line.
    let elapsedLabel: String?
    let onReadAgain: () -> Void
    let onBack: () -> Void

    @Environment(\.tide) private var tide
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    var body: some View {
        ZStack {
            tide.water
                .ignoresSafeArea()
            if verticalSizeClass == UserInterfaceSizeClass.compact {
                compactLayout
            } else {
                regularLayout
            }
        }
    }

    // MARK: Portrait

    private var regularLayout: some View {
        VStack(spacing: 0) {
            Spacer(minLength: TideSpace.s)
            ReaderCompletionAnimation(side: 220)
            ReaderCompletionText(
                title: title,
                elapsedLabel: elapsedLabel,
                headlineSize: 52,
                alignment: HorizontalAlignment.center
            )
            .padding(.top, TideSpace.l)
            Spacer(minLength: TideSpace.l)
            ReaderCompletionButtons(isCompact: false, onReadAgain: onReadAgain, onBack: onBack)
                .padding(.bottom, TideSpace.s)
        }
        .padding(.horizontal, TideSpace.screenMargin)
    }

    // MARK: Landscape (compact height)

    private var compactLayout: some View {
        HStack(alignment: .center, spacing: TideSpace.xl) {
            ReaderCompletionAnimation(side: 150)
            VStack(alignment: .leading, spacing: TideSpace.m) {
                ReaderCompletionText(
                    title: title,
                    elapsedLabel: elapsedLabel,
                    headlineSize: 36,
                    alignment: HorizontalAlignment.leading
                )
                ReaderCompletionButtons(isCompact: true, onReadAgain: onReadAgain, onBack: onBack)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, TideSpace.screenMargin)
        .padding(.vertical, TideSpace.s)
    }
}

// MARK: - Pieces

private struct ReaderCompletionAnimation: View {
    let side: CGFloat

    var body: some View {
        OneShotLottie(
            name: TideLottie.tideComplete.rawValue,
            trigger: 1,
            loopTailFrom: 120.0 / 180.0
        )
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }
}

private struct ReaderCompletionText: View {
    let title: String
    let elapsedLabel: String?
    let headlineSize: CGFloat
    let alignment: HorizontalAlignment

    @Environment(\.tide) private var tide

    private var textAlignment: TextAlignment {
        return alignment == HorizontalAlignment.leading ? TextAlignment.leading : TextAlignment.center
    }

    var body: some View {
        VStack(alignment: alignment, spacing: 0) {
            TideHeadline("The end. For now.", size: headlineSize)
                .multilineTextAlignment(textAlignment)
                .accessibilityIdentifier("completion.title")
            Text(verbatim: title)
                .font(Font.callout.weight(.semibold))
                .foregroundStyle(tide.primaryText)
                .multilineTextAlignment(textAlignment)
                .lineLimit(3)
                .padding(.top, 18)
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

    var body: some View {
        Group {
            if isCompact {
                HStack(alignment: .center, spacing: TideSpace.l) {
                    readAgain(fullWidth: false)
                    back
                }
            } else {
                VStack(alignment: .center, spacing: 6) {
                    readAgain(fullWidth: true)
                    back
                }
            }
        }
    }

    private func readAgain(fullWidth: Bool) -> some View {
        Button(action: onReadAgain) {
            Label {
                Text(verbatim: "Read again")
            } icon: {
                Image(systemName: "arrow.counterclockwise")
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(TidePrimaryButtonStyle(fullWidth: fullWidth))
        .accessibilityLabel(Text(verbatim: "Read again"))
        .accessibilityIdentifier("completion.again")
    }

    private var back: some View {
        Button(action: onBack) {
            Text(verbatim: "Back to library")
        }
        .buttonStyle(TideTextButtonStyle(underlined: true))
        .accessibilityLabel(Text(verbatim: "Back to library"))
        .accessibilityIdentifier("completion.back")
    }
}
