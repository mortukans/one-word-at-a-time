// ReaderHintCard.swift — the first-session hint: what the swipes and the tap do.
// Shown under the top bar until it is dismissed or the reader is played for the first time.

import SwiftUI

struct ReaderHintCard: View {
    /// `false` drops the `swipe_hint` animation (compact heights).
    let showsAnimation: Bool
    let onDismiss: () -> Void

    static let message: String = "Swipe sideways for speed, up or down for words. Tap to pause."

    @Environment(\.tide) private var tide

    var body: some View {
        HStack(alignment: .center, spacing: TideSpace.m) {
            if showsAnimation {
                LoopingLottie(
                    name: TideLottie.swipeHint.rawValue,
                    tint: tide.isDark ? tide.primaryText : nil
                )
                .frame(width: 60, height: 60)
            }
            Text(verbatim: ReaderHintCard.message)
                .font(Font.footnote.weight(.semibold))
                .foregroundStyle(tide.primaryText)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("reader.hint")
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(Font.system(size: 14, weight: .semibold))
                    .foregroundStyle(tide.primaryText)
                    .frame(width: TideLayout.touchMin, height: TideLayout.touchMin)
                    .contentShape(Rectangle())
            }
            .buttonStyle(TidePressScaleStyle())
            .accessibilityLabel(Text(verbatim: "Dismiss hint"))
            .accessibilityIdentifier("reader.hintDismiss")
        }
        .padding(.leading, TideSpace.l)
        .padding(.trailing, TideSpace.xs)
        .padding(.vertical, TideSpace.s)
        .background(
            RoundedRectangle(cornerRadius: TideRadius.card, style: .continuous)
                .fill(tide.surface)
        )
        .tideCardShadow()
    }
}
