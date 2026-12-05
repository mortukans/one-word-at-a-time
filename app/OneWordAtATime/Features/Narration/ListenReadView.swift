// ListenReadView.swift — "listen & read": the narration plays and the text appears one word at a
// time, at the pivot, in sync with the voice (captions in the one-word format). The word index is
// driven by the audio clock via NarrationTiming, not by a WPM setting.

import SwiftUI

struct ListenReadView: View {
    let title: String
    let itemID: String
    let bodyText: String
    let voices: [NarrationVoice]
    let onClose: () -> Void

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc
    @Environment(AppModel.self) private var model

    @State private var player: AudioNarrationPlayer = AudioNarrationPlayer()
    @State private var selectedVoice: NarrationVoice
    @State private var timing: NarrationTiming?
    @State private var tokens: [String]
    @State private var scrubbing: Bool = false
    @State private var scrubTime: Double = 0
    @State private var available: Bool = true

    init(title: String, itemID: String, bodyText: String, voices: [NarrationVoice], onClose: @escaping () -> Void) {
        self.title = title
        self.itemID = itemID
        self.bodyText = bodyText
        self.voices = voices
        self.onClose = onClose
        let initial: NarrationVoice = NarrationCatalog.defaultVoice(for: itemID) ?? voices.first ?? .female
        self._selectedVoice = State(initialValue: initial)
        self._tokens = State(initialValue: Tokenizer.tokenize(bodyText).map { $0.text })
    }

    // MARK: Body

    var body: some View {
        ZStack {
            TideView(progress: progressFraction, wpm: 300, isAnimating: player.isPlaying)
            ReaderWordArea(words: [currentWord], fontSize: model.preferences.fontSize)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            // Tap anywhere to play / pause.
            Color.clear
                .contentShape(Rectangle())
                .ignoresSafeArea()
                .onTapGesture { player.togglePlay() }
                .accessibilityElement()
                .accessibilityLabel(Text(verbatim: loc("Listen and read")))
                .accessibilityValue(Text(verbatim: player.isPlaying ? loc("Playing") : loc("Paused")))
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { player.togglePlay() }
                .accessibilityIdentifier("listenRead.surface")
            controls
        }
        .background(tide.background.ignoresSafeArea())
        .onAppear { loadVoice(selectedVoice, autoplay: true) }
        .onDisappear { player.stop() }
        .onChange(of: selectedVoice) { _, _ in
            loadVoice(selectedVoice, autoplay: player.isPlaying)
        }
    }

    // MARK: Controls

    private var controls: some View {
        VStack(spacing: 0) {
            topBar
            Spacer(minLength: 0)
            bottomBar
        }
    }

    private var topBar: some View {
        HStack(alignment: .center, spacing: TideSpace.m) {
            Button(action: onClose) {
                Text(verbatim: loc("Done"))
            }
            .buttonStyle(TideTextButtonStyle())
            .accessibilityIdentifier("listenRead.done")
            Spacer(minLength: TideSpace.s)
            if voices.count > 1 {
                voicePicker
            }
        }
        .padding(.horizontal, TideSpace.screenMargin)
        .padding(.top, TideSpace.s)
    }

    private var voicePicker: some View {
        Picker(loc("Voice"), selection: $selectedVoice) {
            ForEach(voices) { (voice: NarrationVoice) in
                Text(verbatim: loc(voice.label)).tag(voice)
            }
        }
        .pickerStyle(.segmented)
        .frame(maxWidth: 180)
        .accessibilityLabel(Text(verbatim: loc("Voice")))
        .accessibilityIdentifier("listenRead.voice")
    }

    private var bottomBar: some View {
        VStack(spacing: TideSpace.s) {
            if !available {
                Text(verbatim: loc("This narration couldn't be played."))
                    .font(TideFont.body)
                    .foregroundStyle(tide.secondaryText)
            }
            scrubber
            HStack {
                Text(verbatim: NarrationPlayerTime.string(displayTime))
                Spacer()
                Text(verbatim: "-" + NarrationPlayerTime.string(max(player.duration - displayTime, 0)))
            }
            .font(Font.footnote.monospacedDigit())
            .foregroundStyle(tide.secondaryText)
            playButton
        }
        .padding(.horizontal, TideSpace.screenMargin)
        .padding(.bottom, TideSpace.xl)
    }

    private var scrubber: some View {
        Slider(
            value: Binding<Double>(
                get: { scrubbing ? scrubTime : player.currentTime },
                set: { scrubTime = $0 }
            ),
            in: 0...max(player.duration, 0.01),
            onEditingChanged: { editing in
                if editing {
                    scrubbing = true
                    scrubTime = player.currentTime
                } else {
                    player.seek(to: scrubTime)
                    scrubbing = false
                }
            }
        )
        .tint(tide.accentText)
        .accessibilityIdentifier("listenRead.scrubber")
    }

    private var playButton: some View {
        Button(action: { player.togglePlay() }) {
            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                .font(Font.system(size: 30, weight: .bold))
                .foregroundStyle(tide.onAction)
                .frame(width: 68, height: 68)
                .background(Circle().fill(tide.actionFill))
                .contentShape(Circle())
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityLabel(Text(verbatim: player.isPlaying ? loc("Pause narration") : loc("Play narration")))
        .accessibilityIdentifier("listenRead.playPause")
    }

    // MARK: Derived

    private var displayTime: Double {
        return scrubbing ? scrubTime : player.currentTime
    }

    private var progressFraction: Double {
        guard player.duration > 0 else { return 0 }
        return min(max(displayTime / player.duration, 0), 1)
    }

    private var syncable: Bool {
        guard let timing else { return false }
        return timing.starts.count == tokens.count && !tokens.isEmpty
    }

    private var currentWord: String {
        guard syncable, let timing else {
            return tokens.first ?? ""
        }
        let index: Int = min(timing.index(at: displayTime), tokens.count - 1)
        return tokens[index]
    }

    // MARK: Loading

    private func loadVoice(_ voice: NarrationVoice, autoplay: Bool) {
        timing = NarrationTiming.load(itemID: itemID, voice: voice)
        let ok: Bool = player.load(itemID: itemID, voice: voice)
        available = ok
        scrubbing = false
        scrubTime = 0
        if ok, autoplay {
            player.play()
        }
    }
}

enum NarrationPlayerTime {
    static func string(_ seconds: Double) -> String {
        let total: Int = Int(seconds.rounded())
        let minutes: Int = total / 60
        let secs: Int = total % 60
        return String(format: "%d:%02d", minutes, secs)
    }
}
