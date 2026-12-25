// ReaderLiveView.swift — the reader for a non-empty session: composition, interaction state and
// lifecycle (S06).
//
// Layers, back to front: page colour, the tide, the word, the gesture layer, the 4 pt progress
// line, the transient drag overlays, the controls. While playing with the controls hidden only
// the word, the tide and the line are visible. On completion the reading layers are replaced by
// `ReaderCompletionView`.
//
// Rules kept here:
// - Controls: shown whenever the session is not playing; auto-hide 3 s after the last interaction
//   while playing; never hidden while the sheet or the restart dialog is open, during a drag, or
//   while VoiceOver is running.
// - Speed and group size changed by any control or gesture are written back to the preferences.
// - Leaving the foreground, closing or disappearing suspends the session (pause + save). Nothing
//   ever resumes playback automatically.
// - The idle timer is disabled only while playing in the foreground with "keep screen awake" on.

import Combine
import SwiftUI
import UIKit

/// Everything that should restart (or cancel) the controls' auto-hide countdown.
private struct ReaderAutoHideKey: Hashable {
    let interaction: Int
    let canHide: Bool
}

struct ReaderLiveView: View {
    let session: ReaderSession
    let preferences: Preferences
    let onClose: () -> Void

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(Localization.self) private var loc
    @Environment(AppModel.self) private var model

    @State private var controlsVisible: Bool = true
    @State private var interactionCount: Int = 0
    @State private var isAdjustPresented: Bool = false
    @State private var isRestartConfirmPresented: Bool = false
    @State private var dragAxis: ReaderDragAxis = ReaderDragAxis.undecided
    @State private var transient: ReaderTransientOverlay = ReaderTransientOverlay.none
    @State private var transientDismissToken: Int = 0
    @State private var hintVisible: Bool = false
    /// True when a finished piece is open at its first word (opened again, or "Read again") until
    /// the reader is played or moved: leaving in that state must not overwrite the saved
    /// "completed" record with an empty one.
    @State private var keepsCompletionRecord: Bool = false
    /// Non-nil while the hold-to-peek passage is on screen.
    @State private var peekPassage: PeekPassage? = nil
    /// True while the "What was it about?" quiz cover is on screen.
    @State private var showsQuiz: Bool = false

    // MARK: Body

    var body: some View {
        presenting
            .task(id: autoHideKey) {
                await runAutoHide()
            }
            .task(id: transientDismissToken) {
                await runTransientDismiss()
            }
            .onAppear {
                handleAppear()
            }
            .onDisappear {
                handleDisappear()
            }
            .onChange(of: session.state) { _, newState in
                stateChanged(to: newState)
            }
            .onChange(of: session.wpm) { _, newValue in
                storeWPM(newValue)
            }
            .onChange(of: session.groupSize) { _, newValue in
                storeGroupSize(newValue)
            }
            .onChange(of: scenePhase) { _, newPhase in
                scenePhaseChanged(to: newPhase)
            }
            .onChange(of: preferences.keepScreenAwake) { _, _ in
                updateIdleTimer()
            }
            .onChange(of: voiceOverEnabled) { _, isRunning in
                if isRunning {
                    showControls()
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
                leaveForeground()
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
                leaveForeground()
            }
    }

    private var presenting: some View {
        stage
            .sheet(isPresented: $isAdjustPresented, onDismiss: { noteInteraction() }) {
                ReaderAdjustSheet(
                    session: session,
                    preferences: preferences,
                    onClose: { isAdjustPresented = false }
                )
                .tideTheme(preferences.theme)
            }
            .confirmationDialog(
                Text(verbatim: loc("Start again from the first word?")),
                isPresented: $isRestartConfirmPresented,
                titleVisibility: .visible
            ) {
                Button(role: .destructive) {
                    restartNow()
                } label: {
                    Text(verbatim: loc("Restart"))
                }
                Button(role: .cancel) {
                    noteInteraction()
                } label: {
                    Text(verbatim: loc("Cancel"))
                }
            }
            .fullScreenCover(isPresented: $showsQuiz) {
                quizCover
            }
    }

    private var stage: some View {
        ZStack {
            TideView(
                progress: session.progress,
                wpm: session.wpm,
                isAnimating: session.state == ReaderState.playing
            )
            if isCompleted {
                completionLayer
                    .transition(.opacity)
            } else {
                readingLayers
                    .transition(.opacity)
            }
        }
        .animation(TideMotion.controls, value: isCompleted)
    }

    private var completionLayer: some View {
        ReaderCompletionView(
            title: session.content.title,
            elapsedLabel: ReaderFormat.elapsedLabel(seconds: session.elapsedReadSeconds),
            onReadAgain: { readAgain() },
            onBack: { close() },
            onQuiz: quizFile != nil ? { showsQuiz = true } : nil
        )
    }

    /// The bundled quiz for this piece, if any (nil for user texts or texts without a quiz).
    private var quizFile: QuizFile? {
        guard model.quiz.hasQuiz(forContentKey: session.content.key, contentVersion: session.content.revision) else {
            return nil
        }
        return model.quiz.quiz(forContentKey: session.content.key, contentVersion: session.content.revision)
    }

    @ViewBuilder
    private var quizCover: some View {
        if let file: QuizFile = quizFile {
            QuizFlowView(
                quizFile: file,
                pieceTitle: session.content.title,
                contentKey: session.content.key,
                wpm: session.wpm,
                onReadAgain: {
                    showsQuiz = false
                    readAgain()
                },
                onBackToLibrary: {
                    showsQuiz = false
                    close()
                },
                onClose: { showsQuiz = false }
            )
            .environment(model)
            .environment(loc)
            .tideTheme(preferences.theme)
        }
    }

    private var readingLayers: some View {
        ZStack {
            ReaderWordArea(words: session.words, fontSize: preferences.fontSize)
                .opacity(dragAxis == ReaderDragAxis.horizontal ? 0.2 : 1.0)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            ReaderGestureLayer(
                swipeLeftIsFaster: preferences.swipeLeftIsFaster,
                spokenWords: session.words.joined(separator: " "),
                isPlaying: session.state == ReaderState.playing,
                peekEnabled: preferences.peekEnabled,
                onTap: { togglePlay() },
                onAxisLocked: { (axis: ReaderDragAxis) in axisLocked(axis) },
                onSteps: { (steps: ReaderDragSteps) in applyDragSteps(steps) },
                onDragEnded: { dragEnded() },
                onPeekBegin: { peekBegin() },
                onPeekEnd: { peekEnd() }
            )
            .ignoresSafeArea()
            .zIndex(0)
            ReaderProgressFooter(progress: session.progress)
            ReaderTransientLayer(
                kind: transient,
                wpm: session.wpm,
                groupSize: session.groupSize,
                fontSize: preferences.fontSize,
                swipeLeftIsFaster: preferences.swipeLeftIsFaster,
                isCompact: verticalSizeClass == UserInterfaceSizeClass.compact
            )
            // The controls sit above the full-screen word gesture layer for both drawing and hit
            // testing, so a tap on Done / play never falls through to the tap-to-pause layer.
            controls
                .zIndex(1)
            if let passage: PeekPassage = peekPassage {
                ReaderPeekOverlay(passage: passage, fontSize: preferences.fontSize)
                    .transition(.opacity)
                    .zIndex(2)
            }
        }
    }

    private var controls: some View {
        ReaderControlsOverlay(
            title: session.content.title,
            isPlaying: session.state == ReaderState.playing,
            wpm: session.wpm,
            groupSize: session.groupSize,
            completedWords: session.completedWords,
            tokenCount: session.tokenCount,
            progress: session.progress,
            showsHint: hintVisible,
            actions: controlActions
        )
        .opacity(controlsShown ? 1.0 : 0.0)
        .allowsHitTesting(controlsShown)
        .accessibilityHidden(!controlsShown)
    }

    private var controlActions: ReaderControlActions {
        return ReaderControlActions(
            done: { close() },
            adjust: { openAdjust() },
            togglePlay: { togglePlay() },
            skipBack: { skipBack() },
            skipForward: { skipForward() },
            stepWPM: { (steps: Int) in stepWPMFromControl(steps) },
            stepWords: { (delta: Int) in stepWordsFromControl(delta) },
            restart: { requestRestart() },
            dismissHint: { dismissHint() }
        )
    }

    // MARK: Derived state

    private var isCompleted: Bool {
        return session.state == ReaderState.completed
    }

    /// The controls step aside (visually only) while a drag overlay is on screen, so the large
    /// speed value never sits on top of the buttons.
    private var controlsShown: Bool {
        return controlsVisible && transient == ReaderTransientOverlay.none
    }

    private var canAutoHide: Bool {
        if session.state != ReaderState.playing { return false }
        if !controlsVisible { return false }
        if isAdjustPresented || isRestartConfirmPresented { return false }
        if voiceOverEnabled { return false }
        if dragAxis != ReaderDragAxis.undecided { return false }
        if transient != ReaderTransientOverlay.none { return false }
        return true
    }

    private var autoHideKey: ReaderAutoHideKey {
        return ReaderAutoHideKey(interaction: interactionCount, canHide: canAutoHide)
    }

    // MARK: Timers

    private func runAutoHide() async {
        guard canAutoHide else { return }
        let nanoseconds: UInt64 = UInt64(TideMotion.controlsAutoHideSeconds * 1_000_000_000)
        do {
            try await Task.sleep(nanoseconds: nanoseconds)
        } catch {
            return
        }
        guard !Task.isCancelled, canAutoHide else { return }
        withAnimation(TideMotion.controls) {
            controlsVisible = false
        }
    }

    /// The drag overlays stay for 800 ms after the finger lifts, then fade.
    private func runTransientDismiss() async {
        guard transientDismissToken > 0 else { return }
        do {
            try await Task.sleep(nanoseconds: 800_000_000)
        } catch {
            return
        }
        guard !Task.isCancelled, dragAxis == ReaderDragAxis.undecided else { return }
        withAnimation(TideMotion.controls) {
            transient = ReaderTransientOverlay.none
        }
    }

    // MARK: Controls visibility

    private func noteInteraction() {
        interactionCount += 1
    }

    private func showControls() {
        guard !controlsVisible else { return }
        withAnimation(TideMotion.controls) {
            controlsVisible = true
        }
    }

    // MARK: Transport

    private func togglePlay() {
        let wasPlaying: Bool = session.state == ReaderState.playing
        session.togglePlay()
        if wasPlaying {
            TideHaptics.lightImpact()
        }
        noteInteraction()
    }

    private func skipBack() {
        session.skipBack()
        keepsCompletionRecord = false
        noteInteraction()
    }

    private func skipForward() {
        session.skipForward()
        keepsCompletionRecord = false
        noteInteraction()
    }

    private func requestRestart() {
        noteInteraction()
        if session.progress > 0 {
            isRestartConfirmPresented = true
        } else {
            restartNow()
        }
    }

    private func restartNow() {
        session.restart()
        showControls()
        noteInteraction()
    }

    private func readAgain() {
        session.restart()
        keepsCompletionRecord = true
        controlsVisible = true
        noteInteraction()
    }

    // MARK: Speed and words

    /// Returns true when the speed actually changed (false at 100 or 900).
    private func changeWPM(by steps: Int) -> Bool {
        let before: Int = session.wpm
        session.stepWPM(by: steps)
        let after: Int = session.wpm
        if after != before {
            storeWPM(after)
            return true
        }
        return false
    }

    /// Returns true when the group size actually changed (false at 1 or 5).
    private func changeGroupSize(by delta: Int) -> Bool {
        let before: Int = session.groupSize
        session.stepGroupSize(by: delta)
        let after: Int = session.groupSize
        if after != before {
            storeGroupSize(after)
            return true
        }
        return false
    }

    private func stepWPMFromControl(_ steps: Int) {
        if changeWPM(by: steps) {
            TideHaptics.selection()
        }
        noteInteraction()
    }

    private func stepWordsFromControl(_ delta: Int) {
        if changeGroupSize(by: delta) {
            TideHaptics.selection()
        }
        noteInteraction()
    }

    private func storeWPM(_ value: Int) {
        if preferences.wpm != value {
            preferences.wpm = value
        }
    }

    private func storeGroupSize(_ value: Int) {
        if preferences.groupSize != value {
            preferences.groupSize = value
        }
    }

    // MARK: Drags

    private func axisLocked(_ axis: ReaderDragAxis) {
        switch axis {
        case .undecided:
            break
        case .horizontal:
            beginTransient(ReaderTransientOverlay.speed, axis: ReaderDragAxis.horizontal)
        case .vertical:
            beginTransient(ReaderTransientOverlay.words, axis: ReaderDragAxis.vertical)
        }
    }

    /// Shows one drag overlay. If the OTHER one is still lingering it is removed at once, with no
    /// fade, so the two never overlap; its linger timer is cancelled by the new token.
    private func beginTransient(_ overlay: ReaderTransientOverlay, axis: ReaderDragAxis) {
        transientDismissToken += 1
        let replacesOther: Bool = transient != ReaderTransientOverlay.none && transient != overlay
        if replacesOther {
            var transaction: Transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                dragAxis = axis
                transient = overlay
            }
        } else {
            withAnimation(TideMotion.controls) {
                dragAxis = axis
                transient = overlay
            }
        }
    }

    private func applyDragSteps(_ steps: ReaderDragSteps) {
        var changed: Bool = false
        if steps.wpmSteps != 0 {
            if changeWPM(by: steps.wpmSteps) {
                changed = true
            }
        }
        if steps.wordSteps != 0 {
            if changeGroupSize(by: steps.wordSteps) {
                changed = true
            }
        }
        if changed {
            TideHaptics.selection()
        }
    }

    private func dragEnded() {
        withAnimation(TideMotion.controls) {
            dragAxis = ReaderDragAxis.undecided
        }
        transientDismissToken += 1
        noteInteraction()
    }

    // MARK: Sheet, hint, leaving

    private func openAdjust() {
        session.pause()
        updateIdleTimer()
        showControls()
        isAdjustPresented = true
        noteInteraction()
    }

    // MARK: Hold to peek

    /// The word is held: pause playback and reveal the surrounding sentence(s).
    private func peekBegin() {
        if session.state == ReaderState.playing {
            session.pause()
        }
        let passage: PeekPassage = session.peekPassage()
        guard !passage.words.isEmpty else { return }
        TideHaptics.lightImpact()
        withAnimation(TideMotion.controls) {
            peekPassage = passage
        }
        dismissHint()
        noteInteraction()
    }

    /// The finger lifted: dismiss the passage. Playback does not resume on its own.
    private func peekEnd() {
        guard peekPassage != nil else { return }
        withAnimation(TideMotion.controls) {
            peekPassage = nil
        }
        noteInteraction()
    }

    private func dismissHint() {
        if !preferences.readerHintSeen {
            preferences.readerHintSeen = true
        }
        if hintVisible {
            withAnimation(TideMotion.controls) {
                hintVisible = false
            }
        }
    }

    /// Pause (if playing) and save. Skipped only in the untouched state right after "Read again".
    private func saveAndPause() {
        if keepsCompletionRecord && session.state != ReaderState.playing {
            return
        }
        session.suspend()
    }

    private func close() {
        saveAndPause()
        UIApplication.shared.isIdleTimerDisabled = false
        onClose()
    }

    // MARK: Lifecycle

    private func handleAppear() {
        hintVisible = !preferences.readerHintSeen
        controlsVisible = true
        keepsCompletionRecord = model.progress(for: session.content)?.isCompleted ?? false
        updateIdleTimer()
    }

    private func handleDisappear() {
        saveAndPause()
        UIApplication.shared.isIdleTimerDisabled = false
    }

    private func stateChanged(to newState: ReaderState) {
        updateIdleTimer()
        switch newState {
        case .playing:
            keepsCompletionRecord = false
            dismissHint()
        case .paused:
            showControls()
        case .idle:
            showControls()
        case .completed:
            controlsVisible = true
            TideHaptics.success()
        }
    }

    private func scenePhaseChanged(to phase: ScenePhase) {
        switch phase {
        case .active:
            updateIdleTimer()
        case .inactive:
            leaveForeground()
        case .background:
            leaveForeground()
        @unknown default:
            leaveForeground()
        }
    }

    /// Anything other than active: pause, save, release the idle timer, show the controls.
    private func leaveForeground() {
        saveAndPause()
        UIApplication.shared.isIdleTimerDisabled = false
        showControls()
    }

    private func updateIdleTimer() {
        let isPlaying: Bool = session.state == ReaderState.playing
        // Asked of UIKit directly: it is right even where `scenePhase` is not propagated.
        let isActive: Bool = UIApplication.shared.applicationState == UIApplication.State.active
        UIApplication.shared.isIdleTimerDisabled = isPlaying && isActive && preferences.keepScreenAwake
    }
}
