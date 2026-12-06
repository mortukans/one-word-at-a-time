// Narration.swift — which bundled texts have recorded narration, and in which voices.
//
// Audio files live in Resources/Content/audio as "<itemID>-<voice>.mp3" (voice is "f" or "m").
// Pure and free of AVFoundation so it can be unit-tested; the player resolves the actual file.

enum NarrationVoice: String, CaseIterable, Identifiable, Codable {
    case female = "f"
    case male = "m"

    var id: String { rawValue }

    /// English UI label (localized at the call site via `loc`).
    var label: String {
        switch self {
        case .female: return "Woman"
        case .male: return "Man"
        }
    }
}

enum NarrationCatalog {
    /// Item id → voices available, in display order. Only these items show a "Listen" control.
    static let voicesByItem: [String: [NarrationVoice]] = [
        "microfiction-the-receipt": [.female],
        "fables-the-fox-and-the-bell": [.female, .male],
        "fables-the-stone-and-the-stream": [.male],
        "fables-the-patient-sparrow": [.male],
        "sonnets-a-window-in-november": [.male],
        "sonnets-to-the-sea-at-dawn": [.male],
        "sonnets-on-finding-time": [.male],
        "myths-the-keeper-of-the-moon": [.male],
        "myths-where-the-wind-sleeps": [.male],
        "myths-the-first-ember": [.male],
        "legends-the-lantern-on-the-hill": [.male],
        "legends-the-silent-tower": [.male],
        "legends-the-rivers-name": [.male],
        // "parables-a-cup-of-water" and "short-stories-the-other-door" were dropped with their
        // genres; their audio files remain in the repo but are no longer offered.
    ]

    static func voices(for itemID: String) -> [NarrationVoice] {
        return voicesByItem[itemID] ?? []
    }

    static func hasNarration(_ itemID: String) -> Bool {
        return !voices(for: itemID).isEmpty
    }

    /// The default voice to offer (female when present, else the first available).
    static func defaultVoice(for itemID: String) -> NarrationVoice? {
        let available: [NarrationVoice] = voices(for: itemID)
        if available.contains(.female) { return .female }
        return available.first
    }

    /// Resource base name (without extension) for a given item + voice.
    static func resourceBaseName(itemID: String, voice: NarrationVoice) -> String {
        return "\(itemID)-\(voice.rawValue)"
    }
}
