// WelcomeScreen.swift — S00. Shown once, full screen, until "Start reading" is pressed.
// No permission prompts. Text on the water is always `primaryText` (Abyss on aqua).

import SwiftUI

struct WelcomeScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(AppRouter.self) private var router
    @Environment(\.tide) private var tide
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var contentVisible: Bool = false
    @State private var splashTrigger: Int = 0
    @State private var showsHowItWorks: Bool = false
    @State private var startAfterSheet: Bool = false

    init() {}

    var body: some View {
        ZStack {
            WelcomeGround()
            WelcomeWaves()
            WelcomeContent(onStart: start, onHowItWorks: openHowItWorks)
                .opacity(contentVisible ? 1 : 0)
                .allowsHitTesting(contentVisible)
                .accessibilityHidden(!contentVisible)
            WelcomeSplash(trigger: splashTrigger)
                .opacity(contentVisible ? 0 : 1)
        }
        .task {
            await runIntro()
        }
        .sheet(isPresented: $showsHowItWorks, onDismiss: sheetDismissed) {
            WelcomeHowItWorksSheet(model: model, router: router, onStart: requestStartFromSheet)
        }
    }

    // MARK: Actions

    private func start() {
        model.preferences.onboardingSeen = true
    }

    private func openHowItWorks() {
        startAfterSheet = false
        showsHowItWorks = true
    }

    /// "Got it — start reading" inside the sheet: finish onboarding once the sheet has closed.
    private func requestStartFromSheet() {
        startAfterSheet = true
    }

    private func sheetDismissed() {
        if startAfterSheet {
            startAfterSheet = false
            start()
        }
    }

    /// Plays `splash_drop` once, then fades the content in. Skipped under Reduce Motion and in UI tests.
    @MainActor
    private func runIntro() async {
        if contentVisible {
            return
        }
        if reduceMotion || AppLaunch.isUITesting {
            contentVisible = true
            return
        }
        splashTrigger = 1
        do {
            // splash_drop is 96 frames at 60 fps.
            try await Task.sleep(nanoseconds: 1_650_000_000)
        } catch {
            return
        }
        withAnimation(Animation.easeOut(duration: 0.45)) {
            contentVisible = true
        }
    }
}

// MARK: - Sheet

private struct WelcomeHowItWorksSheet: View {
    let model: AppModel
    let router: AppRouter
    let onStart: () -> Void

    var body: some View {
        HowItWorksScreen(showsClose: true, onStart: onStart)
            .environment(model)
            .environment(router)
            .tideTheme(model.preferences.theme)
    }
}

// MARK: - Splash

private struct WelcomeSplash: View {
    let trigger: Int

    var body: some View {
        OneShotLottie(name: TideLottie.splashDrop.rawValue, trigger: trigger)
            .frame(width: 280, height: 280)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - Waves

/// Two waves at the bottom of the screen, drifting at different speeds.
private struct WelcomeWaves: View {
    @Environment(\.tide) private var tide

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            ZStack(alignment: .bottom) {
                WaveBand(height: 300, speed: 0.78, front: backColor, showsBack: false)
                WaveBand(height: 230, speed: 1.17, front: frontColor, showsBack: false)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The taller wave at the back. Dark: the lighter crest (#1C6F76) above the water body.
    private var backColor: Color {
        return tide.isDark ? tide.waterCrest : tide.waterDeep
    }

    /// The wave in front. Dark: solid water (#14505A), clearly lighter than the Trench above it.
    private var frontColor: Color {
        return tide.isDark ? tide.water : tide.waterCrest.opacity(0.55)
    }
}

/// Light and sepia: the whole screen is water. Dark: Trench above, with the water only in the
/// lower part of the screen (drawn by `WelcomeWaves`).
private struct WelcomeGround: View {
    @Environment(\.tide) private var tide

    var body: some View {
        Group {
            if tide.isDark {
                tide.background
            } else {
                tide.water
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

// MARK: - Content

private struct WelcomeContent: View {
    let onStart: () -> Void
    let onHowItWorks: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                WelcomeBrandRow()
                WelcomePool()
                    .padding(.top, 44)
                WelcomeCopy()
                    .padding(.top, 44)
            }
            .padding(.horizontal, TideSpace.screenMargin)
            .padding(.top, 20)
            .padding(.bottom, TideSpace.xl)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            WelcomeActions(onStart: onStart, onHowItWorks: onHowItWorks)
        }
    }
}

private struct WelcomeBrandRow: View {
    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    var body: some View {
        HStack(spacing: 10) {
            WelcomeMark()
            Text(verbatim: loc("One Word at a Time"))
                .tideEyebrow(color: tide.primaryText)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: loc("One Word at a Time")))
        .accessibilityAddTraits(.isHeader)
    }
}

/// The small "pebble" mark: an ink pill with a coral dot above its ripple.
private struct WelcomeMark: View {
    @Environment(\.tide) private var tide

    var body: some View {
        VStack(spacing: 3) {
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(tide.primaryText)
                    .frame(width: 22, height: 9)
                Circle()
                    .fill(tide.pivot)
                    .frame(width: 4, height: 4)
                    .padding(.leading, 5.5)
            }
            Ellipse()
                .stroke(tide.primaryText, lineWidth: 1.6)
                .frame(width: 18, height: 4.4)
        }
        .frame(width: 28, height: 28)
        .accessibilityHidden(true)
    }
}

/// The Foam pool: the app name, one word at a time, each on its pivot letter.
/// Under Reduce Motion the full name is shown and nothing moves.
private struct WelcomePool: View {
    @Environment(\.tide) private var tide
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(Localization.self) private var loc

    @State private var index: Int = 0

    static let words: [String] = ["One", "word", "at", "a", "time."]
    static let diameter: CGFloat = 264
    static let stepNanoseconds: UInt64 = 650_000_000

    var body: some View {
        ZStack {
            Circle()
                .stroke(poolColor.opacity(0.55), lineWidth: 2)
                .scaleEffect(1.14)
            Circle()
                .fill(poolColor)
                .shadow(color: TideShadow.color.opacity(0.18), radius: 24, x: 0, y: 24)
            poolContent
        }
        .frame(width: WelcomePool.diameter, height: WelcomePool.diameter)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: loc("One word at a time")))
        .task(id: reduceMotion) {
            await cycle()
        }
    }

    @ViewBuilder
    private var poolContent: some View {
        if reduceMotion {
            Text(verbatim: loc("One Word\nat a Time"))
                .font(TideFont.display(36, weight: .medium))
                .multilineTextAlignment(.center)
                .foregroundStyle(tide.primaryText)
                .padding(.horizontal, TideSpace.xl)
        } else {
            PivotWordView(word: currentWord, fontSize: ReaderFontSize.medium)
                .frame(width: WelcomePool.diameter)
        }
    }

    /// Foam in light and sepia; in dark the pool is lifted off the Trench background.
    private var poolColor: Color {
        return tide.isDark ? tide.surfaceElevated : tide.background
    }

    private var currentWord: String {
        let count: Int = WelcomePool.words.count
        let safeIndex: Int = ((index % count) + count) % count
        return WelcomePool.words[safeIndex]
    }

    @MainActor
    private func cycle() async {
        if reduceMotion {
            return
        }
        while !Task.isCancelled {
            do {
                try await Task.sleep(nanoseconds: WelcomePool.stepNanoseconds)
            } catch {
                return
            }
            index = (index + 1) % WelcomePool.words.count
        }
    }
}

private struct WelcomeCopy: View {
    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    var body: some View {
        VStack(spacing: 14) {
            TideHeadline(loc("A new way to lose yourself in words."), size: 36)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            Text(verbatim: loc("Stories, poems, or your own text. One word—or a few—at a time."))
                .font(TideFont.body)
                .lineSpacing(TideFont.bodyLineSpacing)
                .multilineTextAlignment(.center)
                .foregroundStyle(tide.primaryText)
                .frame(maxWidth: 300)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct WelcomeActions: View {
    let onStart: () -> Void
    let onHowItWorks: () -> Void

    @Environment(Localization.self) private var loc

    var body: some View {
        VStack(spacing: 6) {
            Button(action: onStart) {
                HStack(spacing: 10) {
                    Text(verbatim: loc("Start reading"))
                    Image(systemName: "arrow.right")
                        .accessibilityHidden(true)
                }
            }
            .buttonStyle(TidePrimaryButtonStyle())
            .accessibilityLabel(Text(verbatim: loc("Start reading")))
            .accessibilityIdentifier("welcome.start")

            Button(action: onHowItWorks) {
                Text(verbatim: loc("How it works"))
            }
            .buttonStyle(TideTextButtonStyle(underlined: true))
            .accessibilityIdentifier("welcome.how")
        }
        .padding(.horizontal, TideSpace.screenMargin)
        .padding(.top, TideSpace.s)
        .padding(.bottom, TideSpace.s)
    }
}
