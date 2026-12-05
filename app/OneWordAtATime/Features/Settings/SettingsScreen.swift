// SettingsScreen.swift — S07 Settings ("Settings" board).
//
// Root screen of the Settings tab. It draws its own title, so the navigation bar is hidden here
// (pushed screens decide for themselves). RootView insets the stack for the floating tab bar.

import SwiftUI
import UIKit

struct SettingsScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(AppRouter.self) private var router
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
            SettingsSectionHeader(title: "Reading")
            SettingsReadingSection(prefs: model.preferences)
            SettingsSectionHeader(title: "Appearance")
            SettingsThemePicker(prefs: model.preferences)
            SettingsSectionHeader(title: "Your data")
            SettingsDataSection(onDelete: { showDeleteDialog = true })
            SettingsSectionHeader(title: "About")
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
                Text("Delete all your texts and progress?"),
                isPresented: $showDeleteDialog,
                titleVisibility: .visible,
                actions: {
                    Button("Delete everything", role: .destructive) {
                        deleteEverything()
                    }
                    Button("Cancel", role: .cancel) {
                    }
                },
                message: {
                    Text("Your texts, bookmarks, reading progress and settings will be erased from this iPhone. The built-in library stays. This can't be undone.")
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
                Text("Couldn't delete."),
                isPresented: $showDeleteFailed,
                actions: {
                    Button("OK") {
                    }
                },
                message: {
                    Text("Nothing was removed. Your iPhone may be low on storage. Please try again.")
                }
            )
            .alert(
                Text("Send feedback by email"),
                isPresented: $showFeedbackFallback,
                actions: {
                    Button("Copy address") {
                        UIPasteboard.general.string = SettingsLinks.feedbackEmail
                    }
                    Button("OK", role: .cancel) {
                    }
                },
                message: {
                    Text(verbatim: "Mail couldn't be opened on this iPhone. Write to " + SettingsLinks.feedbackEmail + ".")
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

    var body: some View {
        Text("Settings")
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

// MARK: - Reading

private struct SettingsReadingSection: View {
    @Bindable var prefs: Preferences

    @Environment(\.tide) private var tide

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
                awakeRow
                SettingsDivider()
                SettingsSwipeRow(prefs: prefs)
            }
        }
    }

    private var pausesRow: some View {
        Toggle(isOn: $prefs.punctuationPauses) {
            SettingsRowTitle(text: "Punctuation pauses")
        }
        .tint(tide.accentText)
        .modifier(SettingsRowFrame())
        .accessibilityHint(Text("Holds a little longer at commas and full stops"))
        .accessibilityIdentifier("settings.punctuationPauses")
    }

    private var awakeRow: some View {
        Toggle(isOn: $prefs.keepScreenAwake) {
            SettingsRowTitle(text: "Keep screen awake while playing")
        }
        .tint(tide.accentText)
        .modifier(SettingsRowFrame())
        .accessibilityIdentifier("settings.keepScreenAwake")
    }
}

private struct SettingsSpeedRow: View {
    let prefs: Preferences

    @Environment(\.tide) private var tide

    var body: some View {
        VStack(alignment: .leading, spacing: TideSpace.s) {
            HStack(alignment: .firstTextBaseline, spacing: TideSpace.s) {
                SettingsRowTitle(text: "Default speed")
                Spacer(minLength: TideSpace.s)
                SettingsRowValue(text: "\(prefs.wpm) WPM")
            }
            .accessibilityHidden(true)
            slider
        }
        .modifier(SettingsRowFrame())
    }

    private var slider: some View {
        Slider(value: wpmBinding, in: lowerBound...upperBound, step: step)
            .tint(tide.accentText)
            .accessibilityLabel(Text("Default speed"))
            .accessibilityValue(Text(verbatim: "\(prefs.wpm) words per minute"))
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

    var body: some View {
        Stepper(value: $prefs.groupSize, in: ReaderLimits.groupRange) {
            HStack(alignment: .firstTextBaseline, spacing: TideSpace.s) {
                SettingsRowTitle(text: "Words on screen")
                Spacer(minLength: TideSpace.s)
                SettingsRowValue(text: "\(prefs.groupSize)")
            }
        }
        .modifier(SettingsRowFrame())
        .accessibilityLabel(Text("Words on screen"))
        .accessibilityValue(Text(verbatim: spokenValue))
        .accessibilityIdentifier("settings.words")
    }

    private var spokenValue: String {
        let count: Int = prefs.groupSize
        return count == 1 ? "1 word on screen" : "\(count) words on screen"
    }
}

private struct SettingsFontSizeRow: View {
    @Bindable var prefs: Preferences

    var body: some View {
        VStack(alignment: .leading, spacing: TideSpace.s) {
            SettingsRowTitle(text: "Font size")
                .accessibilityHidden(true)
            Picker("Font size", selection: $prefs.fontSize) {
                ForEach(ReaderFontSize.allCases) { (size: ReaderFontSize) in
                    Text(verbatim: size.label).tag(size)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityLabel(Text("Reader font size"))
            .accessibilityIdentifier("settings.fontSize")
        }
        .modifier(SettingsRowFrame())
    }
}

private struct SettingsSwipeRow: View {
    @Bindable var prefs: Preferences

    var body: some View {
        VStack(alignment: .leading, spacing: TideSpace.s) {
            SettingsRowTitle(text: "Swipe left means")
                .accessibilityHidden(true)
            Picker("Swipe left means", selection: $prefs.swipeLeftIsFaster) {
                Text("Faster").tag(true)
                Text("Slower").tag(false)
            }
            .pickerStyle(.segmented)
            .accessibilityLabel(Text("Swipe left means"))
            .accessibilityIdentifier("settings.swipeLeft")
        }
        .modifier(SettingsRowFrame())
    }
}

// MARK: - Appearance

private struct SettingsThemePicker: View {
    let prefs: Preferences

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        LazyVGrid(columns: columns, alignment: .center, spacing: TideSpace.s) {
            ForEach(ReaderTheme.allCases) { (theme: ReaderTheme) in
                themeButton(theme)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Theme"))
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
        .accessibilityLabel(Text(verbatim: theme.label + " theme"))
        .accessibilityAddTraits(isSelected ? AccessibilityTraits.isSelected : AccessibilityTraits())
        .accessibilityIdentifier("settings.theme." + theme.rawValue)
    }
}

private struct SettingsThemeTile: View {
    let theme: ReaderTheme
    let isSelected: Bool

    @Environment(\.tide) private var tide

    var body: some View {
        VStack(spacing: 6) {
            SettingsThemeSwatch(theme: theme)
            Text(verbatim: theme.label)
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

    var body: some View {
        VStack(alignment: .leading, spacing: TideSpace.s) {
            promise
            deleteButton
        }
    }

    /// The aqua card. Text on water is always `primaryText`.
    private var promise: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("All reading stays on this iPhone.")
                .tideDisplayFont(22, weight: .regular, italic: false, relativeTo: .title3)
                .foregroundStyle(tide.primaryText)
                .fixedSize(horizontal: false, vertical: true)
            Text("No account, no tracking, no uploads. Deleting the app removes your texts unless you restore an iOS backup.")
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
            Text("Delete all my texts and progress")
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
        .accessibilityHint(Text("Asks for confirmation first"))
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
            SettingsLinkLabel(title: "How it works", symbol: "arrow.right")
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityIdentifier("settings.howItWorks")
    }

    private var privacyRow: some View {
        Link(destination: SettingsLinks.privacyPolicyURL) {
            SettingsLinkLabel(title: "Privacy policy", symbol: "arrow.up.right")
        }
        .accessibilityHint(Text("Opens in your browser"))
        .accessibilityIdentifier("settings.privacy")
    }

    private var acknowledgementsRow: some View {
        Button(action: onAcknowledgements) {
            SettingsLinkLabel(title: "Acknowledgements", symbol: "arrow.right")
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityIdentifier("settings.acknowledgements")
    }

    private var feedbackRow: some View {
        Button(action: onFeedback) {
            SettingsLinkLabel(title: "Send feedback", symbol: "arrow.up.right")
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityHint(Text("Opens an email to the developer"))
        .accessibilityIdentifier("settings.feedback")
    }

    private var versionRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: TideSpace.s) {
            SettingsRowTitle(text: "Version")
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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TideSpace.l) {
                header
                SettingsAcknowledgementCard(
                    title: "lottie-ios",
                    detail: "Plays the app's animations. Copyright Airbnb, Inc. Licensed under the Apache License, Version 2.0."
                )
                SettingsAcknowledgementCard(
                    title: "The built-in library",
                    detail: "Every bundled text is an original work written for One Word at a Time. None is an excerpt, translation or adaptation of an existing work. See LICENSE_ORIGINAL_CONTENT.md in the project repository."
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
        Text("Acknowledgements")
            .tideDisplayFont(28, weight: .regular, italic: false, relativeTo: .title)
            .foregroundStyle(tide.primaryText)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private var doneButton: some View {
        Button(action: onDone) {
            Text("Done")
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
