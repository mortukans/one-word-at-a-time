// HowItWorksScreen.swift — S00 "How it works" + S08 About / Help.
// Used two ways: in a sheet from the welcome screen (`showsClose: true`) and pushed from
// Settings (`Route.howItWorks`, default arguments).

import SwiftUI

struct HowItWorksScreen: View {
    private let showsClose: Bool
    private let onStart: (() -> Void)?

    @Environment(AppModel.self) private var model
    @Environment(\.tide) private var tide
    @Environment(\.dismiss) private var dismiss
    @Environment(Localization.self) private var loc

    /// - Parameters:
    ///   - showsClose: `true` in a sheet: shows a Close button and the "Got it" button.
    ///   - onStart: called by "Got it — start reading" before the sheet closes. When nil, the
    ///     button finishes onboarding itself.
    init(showsClose: Bool = false, onStart: (() -> Void)? = nil) {
        self.showsClose = showsClose
        self.onStart = onStart
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HowItWorksHeader(showsClose: showsClose, onClose: close)
                HowItWorksSteps()
                    .padding(.top, 28)
                HowItWorksDetails()
                    .padding(.top, TideSpace.xl)
                startButton
            }
            .padding(.horizontal, TideSpace.screenMargin)
            .padding(.top, showsClose ? TideSpace.xl : TideSpace.s)
            .padding(.bottom, TideSpace.xl)
        }
        .background(tide.background.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        // Pushed from Settings (whose root hides its bar): keep the system back button.
        .toolbar(showsClose ? Visibility.hidden : Visibility.visible, for: .navigationBar)
        .toolbarBackground(tide.background, for: .navigationBar)
        .toolbarBackground(Visibility.visible, for: .navigationBar)
    }

    @ViewBuilder
    private var startButton: some View {
        if showsClose {
            Button(action: gotIt) {
                Text(verbatim: loc("Got it — start reading"))
            }
            .buttonStyle(TidePrimaryButtonStyle())
            .padding(.top, 28)
            .accessibilityIdentifier("how.start")
        }
    }

    private func close() {
        dismiss()
    }

    private func gotIt() {
        if let onStart = onStart {
            onStart()
        } else {
            model.preferences.onboardingSeen = true
        }
        dismiss()
    }
}

// MARK: - Header

private struct HowItWorksHeader: View {
    let showsClose: Bool
    let onClose: () -> Void

    @Environment(Localization.self) private var loc

    var body: some View {
        VStack(alignment: .leading, spacing: TideSpace.m) {
            HStack(alignment: .center, spacing: TideSpace.m) {
                Text(verbatim: loc("How it works"))
                    .tideEyebrow()
                Spacer(minLength: 0)
                if showsClose {
                    TideRoundIconButton(systemName: "xmark", label: loc("Close"), action: onClose)
                        .accessibilityIdentifier("how.close")
                }
            }
            .frame(minHeight: TideLayout.touchMin)
            TideHeadline(loc("Three small things, then just read."), size: 36)
        }
    }
}

// MARK: - The three steps

private struct HowItWorksSteps: View {
    @Environment(Localization.self) private var loc

    var body: some View {
        VStack(spacing: 14) {
            HowItWorksStepCard(
                ordinal: loc("one"),
                title: loc("Choose text"),
                message: loc("A story, a poem, or something you paste in.")
            ) {
                HowItWorksChooseArt()
            }
            HowItWorksStepCard(
                ordinal: loc("two"),
                title: loc("Press play"),
                message: loc("Words arrive at one fixed point. Tap anywhere to pause.")
            ) {
                HowItWorksPlayArt()
            }
            HowItWorksStepCard(
                ordinal: loc("three"),
                title: loc("Swipe to set your pace"),
                message: loc("Left is faster, right is slower. Up shows more words, down fewer.")
            ) {
                HowItWorksSwipeArt()
            }
        }
    }
}

private struct HowItWorksStepCard<Art: View>: View {
    private let ordinal: String
    private let title: String
    private let message: String
    private let art: Art

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(ordinal: String, title: String, message: String, @ViewBuilder art: () -> Art) {
        self.ordinal = ordinal
        self.title = title
        self.message = message
        self.art = art()
    }

    var body: some View {
        TideCard(padding: TideSpace.l) {
            layout
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var layout: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: TideSpace.l) {
                art
                HowItWorksStepText(ordinal: ordinal, title: title, message: message)
            }
        } else {
            HStack(alignment: .center, spacing: TideSpace.l) {
                art
                HowItWorksStepText(ordinal: ordinal, title: title, message: message)
            }
        }
    }
}

private struct HowItWorksStepText: View {
    let ordinal: String
    let title: String
    let message: String

    @Environment(\.tide) private var tide

    var body: some View {
        VStack(alignment: .leading, spacing: TideSpace.xs) {
            Text(verbatim: ordinal)
                .tideDisplayFont(15, weight: .regular, italic: true, relativeTo: .subheadline)
                .foregroundStyle(tide.accentText)
            Text(verbatim: title)
                .font(Font.title3.weight(.semibold))
                .foregroundStyle(tide.primaryText)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: message)
                .font(Font.subheadline)
                .foregroundStyle(tide.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Step illustrations (decorative)

private enum HowItWorksArt {
    static let side: CGFloat = 96
}

private struct HowItWorksChooseArt: View {
    @Environment(\.tide) private var tide

    var body: some View {
        VStack(spacing: 7) {
            Capsule().fill(tide.surface).frame(height: 14)
            Capsule().fill(tide.water).frame(height: 14)
            Capsule().fill(tide.surface).frame(height: 14)
        }
        .padding(.horizontal, 14)
        .frame(width: HowItWorksArt.side, height: HowItWorksArt.side)
        .background(
            RoundedRectangle(cornerRadius: TideRadius.control, style: .continuous)
                .fill(tide.surfaceElevated)
        )
        .accessibilityHidden(true)
    }
}

private struct HowItWorksPlayArt: View {
    @Environment(\.tide) private var tide

    var body: some View {
        ZStack {
            Circle()
                .fill(tide.actionFill)
                .frame(width: 52, height: 52)
            Image(systemName: "play.fill")
                .font(Font.system(size: 20, weight: .semibold))
                .foregroundStyle(tide.onAction)
                .offset(x: 2)
        }
        .frame(width: HowItWorksArt.side, height: HowItWorksArt.side)
        .background(
            RoundedRectangle(cornerRadius: TideRadius.control, style: .continuous)
                .fill(tide.water)
        )
        .accessibilityHidden(true)
    }
}

/// Two plain arrows: sideways for speed, up and down for words. Reads in every theme.
private struct HowItWorksSwipeArt: View {
    @Environment(\.tide) private var tide

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "arrow.left.and.right")
            Image(systemName: "arrow.up.and.down")
        }
        .font(Font.system(size: 26, weight: .semibold))
        .foregroundStyle(tide.accentText)
        .frame(width: HowItWorksArt.side, height: HowItWorksArt.side)
        .background(
            RoundedRectangle(cornerRadius: TideRadius.control, style: .continuous)
                .fill(tide.surfaceElevated)
        )
        .accessibilityHidden(true)
    }
}

// MARK: - S08 paragraphs

private struct HowItWorksDetails: View {
    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(verbatim: loc("Prefer buttons? Every gesture has a button twin under “Adjust reading”."))
                .font(TideFont.meta)
                .foregroundStyle(tide.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

            HowItWorksParagraph(
                title: loc("What words per minute means"),
                message: HowItWorksCopy.wpm(loc)
            )
            HowItWorksParagraph(
                title: loc("Two gestures, and a button for each"),
                message: HowItWorksCopy.gestures(loc)
            )
            HowItWorksParagraph(
                title: loc("Your own text"),
                message: HowItWorksCopy.limit(loc)
            )
            HowItWorksParagraph(
                title: loc("Everything stays on this iPhone"),
                message: HowItWorksCopy.privacy(loc)
            )
            HowItWorksParagraph(
                title: loc("An honest note"),
                message: HowItWorksCopy.disclaimer(loc)
            )
        }
    }
}

private struct HowItWorksParagraph: View {
    let title: String
    let message: String

    @Environment(\.tide) private var tide

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: title)
                .font(TideFont.label)
                .foregroundStyle(tide.primaryText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: message)
                .font(TideFont.body)
                .lineSpacing(TideFont.bodyLineSpacing)
                .foregroundStyle(tide.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The long paragraphs. Whole strings, because each one is a key of the translation tables.
@MainActor
private enum HowItWorksCopy {
    static func wpm(_ loc: Localization) -> String {
        let range: ClosedRange<Int> = ReaderLimits.wpmRange
        return loc.fmt("Words per minute (WPM) is how many words pass the fixed point in one minute. At %d WPM, a 500-word story takes about two minutes. You can choose any speed from %d to %d, in steps of %d.",
                       ReaderLimits.wpmDefault, range.lowerBound, range.upperBound, ReaderLimits.wpmStep)
    }

    static func gestures(_ loc: Localization) -> String {
        let range: ClosedRange<Int> = ReaderLimits.groupRange
        return loc.fmt("Swipe sideways to change the speed: left is faster and right is slower, and you can flip that in Settings. Swipe up or down to show more or fewer words at once, from %d to %d. Neither gesture is required: the speed stepper, the words control and the sliders under “Adjust reading” do exactly the same.",
                       range.lowerBound, range.upperBound)
    }

    static func limit(_ loc: Localization) -> String {
        return loc.fmt("Paste or import plain text of up to %@ characters. Longer text is never cut silently; you are asked to shorten it first.",
                       loc.number(ReaderLimits.maxTextCharacters))
    }

    static func privacy(_ loc: Localization) -> String {
        return loc("Your texts, bookmarks and reading progress are stored only on this device. There is no account and no tracking, and nothing you read or write is uploaded.")
    }

    static func disclaimer(_ loc: Localization) -> String {
        return loc("Faster is not the same as better. Reading one word at a time can feel effortless, but a higher speed does not necessarily mean better comprehension. Choose the pace at which you still understand and enjoy the text.")
    }
}
