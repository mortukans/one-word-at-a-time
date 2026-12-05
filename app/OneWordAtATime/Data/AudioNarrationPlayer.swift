// AudioNarrationPlayer.swift — plays a bundled narration .mp3 with AVAudioPlayer.
//
// One player at a time. Loading a different voice/item swaps the file and resets the clock. The
// audio session uses .playback so narration is audible even with the ring switch on silent, matching
// how people expect an audiobook to behave.

import AVFoundation
import Foundation
import Observation

@MainActor
@Observable
final class AudioNarrationPlayer: NSObject, AVAudioPlayerDelegate {
    private(set) var isPlaying: Bool = false
    private(set) var currentTime: Double = 0
    private(set) var duration: Double = 0
    private(set) var isLoaded: Bool = false
    /// The voice currently loaded, if any.
    private(set) var voice: NarrationVoice?

    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var loadedKey: String?

    // MARK: Loading

    /// Loads `itemID` in `voice`. Returns false when the file is missing or cannot be decoded.
    /// A no-op (returns true) when that exact file is already loaded.
    @discardableResult
    func load(itemID: String, voice: NarrationVoice) -> Bool {
        let key: String = NarrationCatalog.resourceBaseName(itemID: itemID, voice: voice)
        if loadedKey == key, isLoaded {
            return true
        }
        guard let url: URL = AudioNarrationPlayer.url(forBaseName: key) else {
            reset()
            return false
        }
        do {
            let created: AVAudioPlayer = try AVAudioPlayer(contentsOf: url)
            created.delegate = self
            created.prepareToPlay()
            stopTicker()
            player = created
            duration = created.duration
            currentTime = 0
            isPlaying = false
            isLoaded = true
            self.voice = voice
            loadedKey = key
            return true
        } catch {
            reset()
            return false
        }
    }

    // MARK: Transport

    func play() {
        guard let player else { return }
        activateSession()
        if player.play() {
            isPlaying = true
            startTicker()
        }
    }

    func pause() {
        guard let player else { return }
        player.pause()
        isPlaying = false
        currentTime = player.currentTime
        stopTicker()
    }

    func togglePlay() {
        if isPlaying { pause() } else { play() }
    }

    /// Seeks to `seconds` (clamped). Keeps playing if it was playing.
    func seek(to seconds: Double) {
        guard let player else { return }
        let clamped: Double = min(max(seconds, 0), max(duration, 0))
        player.currentTime = clamped
        currentTime = clamped
    }

    func skip(by seconds: Double) {
        seek(to: currentTime + seconds)
    }

    /// Stops playback and releases the session. Keeps the loaded file so it can resume later.
    func stop() {
        player?.pause()
        isPlaying = false
        stopTicker()
        deactivateSession()
    }

    // MARK: AVAudioPlayerDelegate

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            self.isPlaying = false
            self.currentTime = self.duration
            self.stopTicker()
            self.deactivateSession()
        }
    }

    // MARK: Private

    private func reset() {
        stopTicker()
        player = nil
        duration = 0
        currentTime = 0
        isPlaying = false
        isLoaded = false
        voice = nil
        loadedKey = nil
    }

    private func startTicker() {
        stopTicker()
        ticker = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self, let player = self.player, self.isPlaying else { return }
                self.currentTime = player.currentTime
                try? await Task.sleep(nanoseconds: 50_000_000)  // 20 Hz: smooth enough for word sync
            }
        }
    }

    private func stopTicker() {
        ticker?.cancel()
        ticker = nil
    }

    private func activateSession() {
        let session: AVAudioSession = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [])
        try? session.setActive(true, options: [])
    }

    private func deactivateSession() {
        let session: AVAudioSession = AVAudioSession.sharedInstance()
        try? session.setActive(false, options: [.notifyOthersOnDeactivation])
    }

    /// Looks for "<baseName>.mp3" across the ways the Content/audio folder may be bundled.
    static func url(forBaseName baseName: String) -> URL? {
        let subdirectories: [String?] = ["Content/audio", "audio", "Resources/Content/audio", nil]
        for subdirectory in subdirectories {
            if let url = Bundle.main.url(forResource: baseName, withExtension: "mp3", subdirectory: subdirectory) {
                return url
            }
        }
        return nil
    }
}
