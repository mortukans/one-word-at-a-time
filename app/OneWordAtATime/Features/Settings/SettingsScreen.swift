// SettingsScreen.swift — S07 Settings ("Settings" board).
//
// Root screen of the Settings tab. It draws its own title, so the navigation bar is hidden here
// (pushed screens decide for themselves). RootView insets the stack for the floating tab bar.

import SwiftUI
import UIKit

struct SettingsScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(AppRouter.self) private var router
    @Environment(Localization.self) private var loc
    @Environment(\.tide) private var tide
    @Environment(\.openURL) private var openURL

    @State private var showDeleteDialog: Bool = false
    @State private var showDeleteFailed: Bool = false
    @State private var showFeedbackFallback: Bool = false
    @State private var showAcknowledgements: Bool = false

    /// Breathing room under the last row. RootView already insets the stack for the floating
    /// tab bar, so this is only a margin.
    private static let bottomMargin: CGFloat = 96 // clears the floating tab bar (the stack inset does not reach this scroll view)

    init() {
    }

    var body: some View {
        withAlerts
    }

    // MARK: Layers

    /// The navigation bar is hidden, so nothing would cover the status bar: a solid strip of
    /// the page colour, exactly as tall as the top safe area, keeps scrolled rows from showing
    /// behind the clock.
    private var scroll: some View {
        GeometryReader { (proxy: GeometryProxy) in
            ScrollView {
                sections
                    .padding(.horizontal, TideSpace.screenMargin)
                    .padding(.top, TideSpace.l)
                    .padding(.bottom, SettingsScreen.bottomMargin)
            }
            .overlay(alignment: .top) {
                SettingsStatusBarBackdrop(height: proxy.safeAreaInsets.top)
            }
        }
        .background(tide.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }

    private var sections: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsTitle()
            SettingsSectionHeader(title: loc("Language"))
            SettingsLanguageSection(prefs: model.preferences)
            SettingsSectionHeader(title: loc("Reading"))
            SettingsReadingSection(prefs: model.preferences)
            SettingsSectionHeader(title: loc("Appearance"))
            SettingsThemePicker(prefs: model.preferences)
            SettingsSectionHeader(title: loc("Your data"))
            SettingsDataSection(onDelete: { showDeleteDialog = true })
            SettingsSectionHeader(title: loc("About"))
            SettingsAboutSection(
                versionLabel: AppModel.appVersionLabel,
                onHowItWorks: { router.push(Route.howItWorks) },
                onAcknowledgements: { showAcknowledgements = true },
                onFeedback: sendFeedback
            )
        }
    }

    private var withSheets: some View {
        scroll
            .confirmationDialog(
                Text(verbatim: loc("Delete all your texts and progress?")),
                isPresented: $showDeleteDialog,
                titleVisibility: .visible,
                actions: {
                    Button(loc("Delete everything"), role: .destructive) {
                        deleteEverything()
                    }
                    Button(loc("Cancel"), role: .cancel) {
                    }
                },
                message: {
                    Text(verbatim: loc("Your texts, bookmarks, reading progress and settings will be erased from this iPhone. The built-in library stays. This can't be undone."))
                }
            )
            .sheet(isPresented: $showAcknowledgements) {
                SettingsAcknowledgementsView(onDone: { showAcknowledgements = false })
                    .environment(\.tide, tide)
                    .presentationDetents([.medium, .large])
            }
    }

    private var withAlerts: some View {
        withSheets
            .alert(
                Text(verbatim: loc("Couldn't delete.")),
                isPresented: $showDeleteFailed,
                actions: {
                    Button(loc("OK")) {
                    }
                },
                message: {
                    Text(verbatim: loc("Nothing was removed. Your iPhone may be low on storage. Please try again."))
                }
            )
            .alert(
                Text(verbatim: loc("Send feedback by email")),
                isPresented: $showFeedbackFallback,
                actions: {
                    Button(loc("Copy address")) {
                        UIPasteboard.general.string = SettingsLinks.feedbackEmail
                    }
                    Button(loc("OK"), role: .cancel) {
                    }
                },
                message: {
                    Text(verbatim: loc("Mail couldn't be opened on this iPhone. Write to ") + SettingsLinks.feedbackEmail + ".")
                }
            )
    }

    // MARK: Actions

    /// Erases texts, bookmarks, progress and settings, then returns to a clean Discover.
    /// `resetAll` also clears `onboardingSeen`, so the welcome screen shows again — intended.
    private func deleteEverything() {
        do {
            try model.resetAllUserData()
            router.resetNavigation()
        } catch {
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 450_000_000)
                showDeleteFailed = true
            }
        }
    }

    private func sendFeedback() {
        guard let url: URL = SettingsLinks.feedbackURL(version: AppModel.appVersionLabel) else {
            showFeedbackFallback = true
            return
        }
        openURL(url) { (accepted: Bool) in
            if !accepted {
                showFeedbackFallback = true
            }
        }
    }
}

// MARK: - Status bar backdrop

/// Sits on the top edge of the scroll view (the bottom of the status bar) and paints the page
/// colour upwards over the status-bar area. Drawn as the background of a zero-height anchor so
/// it does not depend on how `ignoresSafeArea` resolves inside an overlay.
private struct SettingsStatusBarBackdrop: View {
    let height: CGFloat

    @Environment(\.tide) private var tide

    var body: some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: 0)
            .background(alignment: .bottom) {
                tide.background
                    .frame(height: max(height, 0))
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - Title and section headers

private struct SettingsTitle: View {
    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    var body: some View {
        Text(verbatim: loc("Settings"))
            .tideDisplayFont(38, weight: .regular, italic: false, relativeTo: .largeTitle)
            .tracking(TideFont.displayLTracking)
            .foregroundStyle(tide.primaryText)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct SettingsSectionHeader: View {
    let title: String

    var body: some View {
        Text(verbatim: title)
            .tideEyebrow()
            .padding(.horizontal, TideSpace.xs)
            .padding(.top, TideSpace.xl)
            .padding(.bottom, TideSpace.s)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct SettingsDivider: View {
    @Environment(\.tide) private var tide

    var body: some View {
        Rectangle()
            .fill(tide.border)
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}

/// Common padding and minimum height of one row inside a settings card.
private struct SettingsRowFrame: ViewModifier {
    func body(content: Content) -> some View {
        return content
            .padding(.horizontal, TideSpace.l)
            .padding(.vertical, TideSpace.m)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
    }
}

private struct SettingsRowTitle: View {
    let text: String
    @Environment(\.tide) private var tide

    var body: some View {
        Text(verbatim: text)
            .font(TideFont.body)
            .foregroundStyle(tide.primaryText)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct SettingsRowValue: View {
    let text: String
    @Environment(\.tide) private var tide

    var body: some View {
        Text(verbatim: text)
            .font(TideFont.label)
            .foregroundStyle(tide.accentText)
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize()
    }
}

// MARK: - Language

private struct SettingsLanguageSection: View {
    let prefs: Preferences

    var body: some View {
        TideCard(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(AppLanguage.selectable) { (language: AppLanguage) in
                    if language != AppLanguage.selectable.first {
                        SettingsDivider()
                    }
                    SettingsLanguageRow(
                        language: language,
                        isSelected: prefs.appLanguage == language,
                        onSelect: { prefs.appLanguage = language }
                    )
                }
            }
        }
    }
}

private struct SettingsLanguageRow: View {
    let language: AppLanguage
    let isSelected: Bool
    let onSelect: () -> Void

    @Environment(\.tide) private var tide

    var body: some View {
        Button(action: onSelect) {
            HStack(alignment: .center, spacing: TideSpace.s) {
                // The language's own name, so it is legible whatever the current UI language.
                SettingsRowTitle(text: language.endonym)
                Spacer(minLength: TideSpace.s)
                Image(systemName: "checkmark")
                    .font(Font.subheadline.weight(.semibold))
                    .foregroundStyle(tide.accentText)
                    .opacity(isSelected ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .modifier(SettingsRowFrame())
            .contentShape(Rectangle())
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityLabel(Text(verbatim: language.endonym))
        .accessibilityAddTraits(isSelected ? AccessibilityTraits.isSelected : AccessibilityTraits())
        .accessibilityIdentifier("settings.language.\(language.rawValue)")
    }
}

// MARK: - Reading

private struct SettingsReadingSection: View {
    @Bindable var prefs: Preferences

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    var body: some View {
        TideCard(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                SettingsSpeedRow(prefs: prefs)
                SettingsDivider()
                SettingsWordsRow(prefs: prefs)
                SettingsDivider()
                SettingsFontSizeRow(prefs: prefs)
                SettingsDivider()
                pausesRow
                SettingsDivider()
                peekRow
                SettingsDivider()
                awakeRow
                SettingsDivider()
                SettingsSwipeRow(prefs: prefs)
            }
        }
    }

    private var pausesRow: some View {
        Toggle(isOn: $prefs.punctuationPauses) {
            SettingsRowTitle(text: loc("Punctuation pauses"))
        }
        .tint(tide.accentText)
        .modifier(SettingsRowFrame())
        .accessibilityHint(Text(verbatim: loc("Holds a little longer at commas and full stops")))
        .accessibilityIdentifier("settings.punctuationPauses")
    }

    private var peekRow: some View {
        Toggle(isOn: $prefs.peekEnabled) {
            SettingsRowTitle(text: loc("Peek at the full text"))
        }
        .tint(tide.accentText)
        .modifier(SettingsRowFrame())
        .accessibilityHint(Text(verbatim: loc("Hold the word to see the sentence around it.")))
        .accessibilityIdentifier("settings.peek")
    }

    private var awakeRow: some View {
        Toggle(isOn: $prefs.keepScreenAwake) {
            SettingsRowTitle(text: loc("Keep screen awake while playing"))
        }
        .tint(tide.accentText)
        .modifier(SettingsRowFrame())
        .accessibilityIdentifier("settings.keepScreenAwake")
    }
}

/// A title with its value at the end of the line; under the title at accessibility text sizes,
/// where sharing one line would squeeze the title into a column of single letters.
private struct SettingsTitleAndValue: View {
    let title: String
    let value: String

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: TideSpace.xs) {
                SettingsRowTitle(text: title)
                SettingsRowValue(text: value)
            }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: TideSpace.s) {
                SettingsRowTitle(text: title)
                Spacer(minLength: TideSpace.s)
                SettingsRowValue(text: value)
            }
        }
    }
}

private struct SettingsSpeedRow: View {
    let prefs: Preferences

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    var body: some View {
        VStack(alignment: .leading, spacing: TideSpace.s) {
            SettingsTitleAndValue(title: loc("Default speed"), value: "\(prefs.wpm) \(loc("WPM"))")
            .accessibilityHidden(true)
            slider
        }
        .modifier(SettingsRowFrame())
    }

    private var slider: some View {
        Slider(value: wpmBinding, in: lowerBound...upperBound, step: step)
            .tint(tide.accentText)
            .accessibilityLabel(Text(verbatim: loc("Default speed")))
            .accessibilityValue(Text(verbatim: loc.wordsPerMinuteSpoken(prefs.wpm)))
            .accessibilityIdentifier("settings.wpm")
    }

    private var lowerBound: Double {
        return Double(ReaderLimits.wpmRange.lowerBound)
    }

    private var upperBound: Double {
        return Double(ReaderLimits.wpmRange.upperBound)
    }

    private var step: Double {
        return Double(ReaderLimits.wpmStep)
    }

    private var wpmBinding: Binding<Double> {
        let preferences: Preferences = prefs
        return Binding<Double>(
            get: {
                return Double(preferences.wpm)
            },
            set: { (newValue: Double) in
                preferences.wpm = Int(newValue.rounded())
            }
        )
    }
}

private struct SettingsWordsRow: View {
    @Bindable var prefs: Preferences

    @Environment(Localization.self) private var loc

    var body: some View {
        Stepper(value: $prefs.groupSize, in: ReaderLimits.groupRange) {
            SettingsTitleAndValue(title: loc("Words on screen"), value: "\(prefs.groupSize)")
        }
        .modifier(SettingsRowFrame())
        .accessibilityLabel(Text(verbatim: loc("Words on screen")))
        .accessibilityValue(Text(verbatim: loc.wordsOnScreenSpoken(prefs.groupSize)))
        .accessibilityIdentifier("settings.words")
    }
}

private struct SettingsFontSizeRow: View {
    @Bindable var prefs: Preferences

    @Environment(Localization.self) private var loc

    var body: some View {
        VStack(alignment: .leading, spacing: TideSpace.s) {
            SettingsRowTitle(text: loc("Font size"))
                .accessibilityHidden(true)
            Picker(loc("Font size"), selection: $prefs.fontSize) {
                ForEach(ReaderFontSize.allCases) { (size: ReaderFontSize) in
                    Text(verbatim: loc(size.label)).tag(size)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityLabel(Text(verbatim: loc("Reader font size")))
            .accessibilityIdentifier("settings.fontSize")
        }
        .modifier(SettingsRowFrame())
    }
}

private struct SettingsSwipeRow: View {
    @Bindable var prefs: Preferences

    @Environment(Localization.self) private var loc

    var body: some View {
        VStack(alignment: .leading, spacing: TideSpace.s) {
            SettingsRowTitle(text: loc("Swipe left means"))
                .accessibilityHidden(true)
            Picker(loc("Swipe left means"), selection: $prefs.swipeLeftIsFaster) {
                Text(verbatim: loc("Faster")).tag(true)
                Text(verbatim: loc("Slower")).tag(false)
            }
            .pickerStyle(.segmented)
            .accessibilityLabel(Text(verbatim: loc("Swipe left means")))
            .accessibilityIdentifier("settings.swipeLeft")
        }
        .modifier(SettingsRowFrame())
    }
}

// MARK: - Appearance

private struct SettingsThemePicker: View {
    let prefs: Preferences

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(Localization.self) private var loc

    var body: some View {
        LazyVGrid(columns: columns, alignment: .center, spacing: TideSpace.s) {
            ForEach(ReaderTheme.allCases) { (theme: ReaderTheme) in
                themeButton(theme)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: loc("Theme")))
        .accessibilityIdentifier("settings.theme")
    }

    private var columns: [GridItem] {
        let count: Int = dynamicTypeSize.isAccessibilitySize ? 2 : 4
        let item: GridItem = GridItem(.flexible(minimum: 0), spacing: TideSpace.s)
        return Array(repeating: item, count: count)
    }

    private func themeButton(_ theme: ReaderTheme) -> some View {
        let isSelected: Bool = prefs.theme == theme
        return Button {
            prefs.theme = theme
        } label: {
            SettingsThemeTile(theme: theme, isSelected: isSelected)
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityLabel(Text(verbatim: loc(theme.label)))
        .accessibilityAddTraits(isSelected ? AccessibilityTraits.isSelected : AccessibilityTraits())
        .accessibilityIdentifier("settings.theme." + theme.rawValue)
    }
}

private struct SettingsThemeTile: View {
    let theme: ReaderTheme
    let isSelected: Bool

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    var body: some View {
        VStack(spacing: 6) {
            SettingsThemeSwatch(theme: theme)
            Text(verbatim: loc(theme.label))
                .font(Font.footnote.weight(.semibold))
                .foregroundStyle(tide.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            selectionMark
        }
        .padding(.vertical, TideSpace.s)
        .padding(.horizontal, TideSpace.xs)
        .frame(maxWidth: .infinity, minHeight: 84)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(tide.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(isSelected ? tide.primaryText : Color.clear, lineWidth: 2)
        )
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    /// A check under the label, so the choice is not carried by the border colour alone.
    private var selectionMark: some View {
        Image(systemName: "checkmark")
            .font(Font.caption2.weight(.bold))
            .foregroundStyle(tide.primaryText)
            .opacity(isSelected ? 1 : 0)
            .accessibilityHidden(true)
    }
}

private struct SettingsThemeSwatch: View {
    let theme: ReaderTheme

    @Environment(\.tide) private var tide

    var body: some View {
        fill
            .frame(width: 30, height: 30)
            .clipShape(Circle())
            .overlay(Circle().stroke(tide.secondaryText, lineWidth: 1))
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var fill: some View {
        switch theme {
        case .system:
            HStack(spacing: 0) {
                TidePalette.light.background
                TidePalette.dark.background
            }
        case .light:
            TidePalette.light.background
        case .dark:
            TidePalette.dark.background
        case .sepia:
            TidePalette.sepia.background
        }
    }
}

// MARK: - Your data

private struct SettingsDataSection: View {
    let onDelete: () -> Void

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    var body: some View {
        VStack(alignment: .leading, spacing: TideSpace.s) {
            promise
            deleteButton
        }
    }

    /// The aqua card. Text on water is always `primaryText`.
    private var promise: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: loc("All reading stays on this iPhone."))
                .tideDisplayFont(22, weight: .regular, italic: false, relativeTo: .title3)
                .foregroundStyle(tide.primaryText)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: loc("No account, no tracking, no uploads. Deleting the app removes your texts unless you restore an iOS backup."))
                .font(Font.subheadline)
                .foregroundStyle(tide.primaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, TideSpace.l)
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: TideRadius.card, style: .continuous)
                .fill(tide.water)
        )
        .accessibilityElement(children: .combine)
    }

    private var deleteButton: some View {
        Button(action: onDelete) {
            Text(verbatim: loc("Delete all my texts and progress"))
                .font(Font.callout.weight(.semibold))
                .foregroundStyle(tide.danger)
                .multilineTextAlignment(.center)
                .padding(.horizontal, TideSpace.l)
                .padding(.vertical, TideSpace.m)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(
                    RoundedRectangle(cornerRadius: TideRadius.card, style: .continuous)
                        .fill(tide.surface)
                )
                .contentShape(RoundedRectangle(cornerRadius: TideRadius.card, style: .continuous))
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityHint(Text(verbatim: loc("Asks for confirmation first")))
        .accessibilityIdentifier("settings.deleteAll")
    }
}

// MARK: - About

private struct SettingsAboutSection: View {
    let versionLabel: String
    let onHowItWorks: () -> Void
    let onAcknowledgements: () -> Void
    let onFeedback: () -> Void

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    var body: some View {
        TideCard(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                howItWorksRow
                SettingsDivider()
                privacyRow
                SettingsDivider()
                acknowledgementsRow
                SettingsDivider()
                feedbackRow
                SettingsDivider()
                versionRow
            }
        }
    }

    private var howItWorksRow: some View {
        Button(action: onHowItWorks) {
            SettingsLinkLabel(title: loc("How it works"), symbol: "arrow.right")
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityIdentifier("settings.howItWorks")
    }

    private var privacyRow: some View {
        Link(destination: SettingsLinks.privacyPolicyURL) {
            SettingsLinkLabel(title: loc("Privacy policy"), symbol: "arrow.up.right")
        }
        .accessibilityHint(Text(verbatim: loc("Opens in your browser")))
        .accessibilityIdentifier("settings.privacy")
    }

    private var acknowledgementsRow: some View {
        Button(action: onAcknowledgements) {
            SettingsLinkLabel(title: loc("Acknowledgements"), symbol: "arrow.right")
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityIdentifier("settings.acknowledgements")
    }

    private var feedbackRow: some View {
        Button(action: onFeedback) {
            SettingsLinkLabel(title: loc("Send feedback"), symbol: "arrow.up.right")
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityHint(Text(verbatim: loc("Opens an email to the developer")))
        .accessibilityIdentifier("settings.feedback")
    }

    private var versionRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: TideSpace.s) {
            SettingsRowTitle(text: loc("Version"))
            Spacer(minLength: TideSpace.s)
            Text(verbatim: versionLabel)
                .font(Font.subheadline)
                .foregroundStyle(tide.secondaryText)
                .monospacedDigit()
        }
        .modifier(SettingsRowFrame())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("settings.version")
    }
}

private struct SettingsLinkLabel: View {
    let title: String
    let symbol: String

    @Environment(\.tide) private var tide

    var body: some View {
        HStack(alignment: .center, spacing: TideSpace.s) {
            SettingsRowTitle(text: title)
            Spacer(minLength: TideSpace.s)
            Image(systemName: symbol)
                .font(Font.subheadline.weight(.semibold))
                .foregroundStyle(tide.accentText)
                .accessibilityHidden(true)
        }
        .modifier(SettingsRowFrame())
        .contentShape(Rectangle())
    }
}

// MARK: - Acknowledgements

struct SettingsAcknowledgementsView: View {
    let onDone: () -> Void

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TideSpace.l) {
                header
                SettingsAcknowledgementCard(
                    title: "lottie-ios",
                    detail: loc("Plays the app's animations. Copyright Airbnb, Inc. Licensed under the Apache License, Version 2.0.")
                )
                SettingsAcknowledgementCard(
                    title: loc("The built-in library"),
                    detail: loc("Every English text is an original work written for One Word at a Time. The Latvian and Russian starter texts are works in the public domain, credited to their authors or marked as traditional. See LICENSE_ORIGINAL_CONTENT.md in the project repository.")
                )
            }
            .padding(.horizontal, TideSpace.screenMargin)
            .padding(.top, TideSpace.xl)
            .padding(.bottom, TideSpace.xxl)
        }
        .background(tide.background.ignoresSafeArea())
    }

    private var header: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: TideSpace.m) {
                title
                Spacer(minLength: TideSpace.s)
                doneButton
            }
            VStack(alignment: .leading, spacing: TideSpace.s) {
                doneButton
                title
            }
        }
    }

    private var title: some View {
        Text(verbatim: loc("Acknowledgements"))
            .tideDisplayFont(28, weight: .regular, italic: false, relativeTo: .title)
            .foregroundStyle(tide.primaryText)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private var doneButton: some View {
        Button(action: onDone) {
            Text(verbatim: loc("Done"))
        }
        .buttonStyle(TideTextButtonStyle())
        .accessibilityIdentifier("settings.acknowledgements.done")
    }
}

private struct SettingsAcknowledgementCard: View {
    let title: String
    let detail: String

    @Environment(\.tide) private var tide

    var body: some View {
        TideCard {
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: title)
                    .font(TideFont.label)
                    .foregroundStyle(tide.primaryText)
                Text(verbatim: detail)
                    .font(TideFont.body)
                    .lineSpacing(TideFont.bodyLineSpacing)
                    .foregroundStyle(tide.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
