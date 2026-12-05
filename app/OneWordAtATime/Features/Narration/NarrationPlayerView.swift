// NarrationPlayerView.swift — the "Listen" sheet: a simple narration player for a bundled text.
//
// Separate from the one-word reader: this just plays the recording (audiobook-style), with a
// man/woman voice toggle where both were recorded.

import SwiftUI

struct NarrationPlayerView: View {
    let title: String
    let itemID: String
    let voices: [NarrationVoice]
    let onClose: () -> Void

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    @State private var player: AudioNarrationPlayer = AudioNarrationPlayer()
    @State private var selectedVoice: NarrationVoice
    @State private var scrubbing: Bool = false
    @State private var scrubTime: Double = 0
    @State private var unavailable: Bool = false

    init(title: String, itemID: String, voices: [NarrationVoice], onClose: @escaping () -> Void) {
        self.title = title
        self.itemID = itemID
        self.voices = voices
        self.onClose = onClose
        let initial: NarrationVoice = NarrationCatalog.defaultVoice(for: itemID) ?? voices.first ?? .female
        self._selectedVoice = State(initialValue: initial)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: TideSpace.l) {
            header
            if unavailable {
                Text(verbatim: loc("This narration couldn't be played."))
                    .font(TideFont.body)
                    .foregroundStyle(tide.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, TideSpace.xl)
            } else {
                if voices.count > 1 {
                    voicePicker
                }
                Spacer(minLength: 0)
                scrubber
                transport
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, TideSpace.screenMargin)
        .padding(.top, TideSpace.xl)
        .padding(.bottom, TideSpace.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .presentationDetents([PresentationDetent.medium])
        .presentationCornerRadius(TideRadius.sheet)
        .presentationBackground(tide.surface)
        .presentationDragIndicator(.visible)
        .onAppear { loadCurrent(autoplay: false) }
        .onDisappear { player.stop() }
        .onChange(of: selectedVoice) { _, _ in
            let wasPlaying: Bool = player.isPlaying
            loadCurrent(autoplay: wasPlaying)
        }
    }

    // MARK: Pieces

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: TideSpace.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: loc("Listen"))
                    .tideEyebrow()
                TideHeadline(title, size: 26)
                    .minimumScaleFactor(0.6)
                    .lineLimit(2)
            }
            Spacer(minLength: TideSpace.s)
            TideRoundIconButton(systemName: "xmark", label: loc("Close"), action: onClose)
                .accessibilityIdentifier("narration.close")
        }
    }

    private var voicePicker: some View {
        Picker(loc("Voice"), selection: $selectedVoice) {
            ForEach(voices) { (voice: NarrationVoice) in
                Text(verbatim: loc(voice.label)).tag(voice)
            }
        }
        .pickerStyle(.segmented)
        .accessibilityLabel(Text(verbatim: loc("Voice")))
        .accessibilityIdentifier("narration.voice")
    }

    private var scrubber: some View {
        VStack(spacing: 4) {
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
            .accessibilityIdentifier("narration.scrubber")
            HStack {
                Text(verbatim: NarrationPlayerView.timeString(scrubbing ? scrubTime : player.currentTime))
                Spacer()
                Text(verbatim: "-" + NarrationPlayerView.timeString(max(player.duration - (scrubbing ? scrubTime : player.currentTime), 0)))
            }
            .font(Font.footnote.monospacedDigit())
            .foregroundStyle(tide.secondaryText)
        }
    }

    private var transport: some View {
        HStack(spacing: TideSpace.xxl) {
            skipButton(systemName: "gobackward.15", by: -15, label: loc("Skip back 15 seconds"), id: "narration.back")
            Button(action: { player.togglePlay() }) {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(Font.system(size: 34, weight: .bold))
                    .foregroundStyle(tide.onAction)
                    .frame(width: 76, height: 76)
                    .background(Circle().fill(tide.actionFill))
                    .contentShape(Circle())
            }
            .buttonStyle(TidePressScaleStyle())
            .accessibilityLabel(Text(verbatim: player.isPlaying ? loc("Pause narration") : loc("Play narration")))
            .accessibilityIdentifier("narration.playPause")
            skipButton(systemName: "goforward.15", by: 15, label: loc("Skip forward 15 seconds"), id: "narration.forward")
        }
        .frame(maxWidth: .infinity)
    }

    private func skipButton(systemName: String, by seconds: Double, label: String, id: String) -> some View {
        Button(action: { player.skip(by: seconds) }) {
            Image(systemName: systemName)
                .font(Font.system(size: 26, weight: .semibold))
                .foregroundStyle(tide.primaryText)
                .frame(width: 52, height: 52)
                .contentShape(Rectangle())
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityLabel(Text(verbatim: label))
        .accessibilityIdentifier(id)
    }

    // MARK: Actions

    private func loadCurrent(autoplay: Bool) {
        let ok: Bool = player.load(itemID: itemID, voice: selectedVoice)
        unavailable = !ok
        scrubbing = false
        scrubTime = 0
        if ok, autoplay {
            player.play()
        }
    }

    static func timeString(_ seconds: Double) -> String {
        let total: Int = Int(seconds.rounded())
        let minutes: Int = total / 60
        let secs: Int = total % 60
        return String(format: "%d:%02d", minutes, secs)
    }
}
