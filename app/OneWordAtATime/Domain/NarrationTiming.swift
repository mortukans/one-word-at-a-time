// NarrationTiming.swift — per-token start times for a narration, so the one-word view can be driven
// by the audio clock. Generated offline by aligning each recording to the known text; the starts
// array lines up 1:1 with Tokenizer.tokenize(text). Bundled as "<itemID>-<voice>.align.json".

import Foundation

struct NarrationTiming: Codable, Equatable {
    let item: String
    let voice: String
    let version: Int
    let tokenCount: Int
    let textHash: String
    /// Start time (seconds) of each token, non-decreasing, count == tokenCount.
    let starts: [Double]

    /// Index of the token that should be visible at playback time `time`
    /// (the largest i with starts[i] <= time).
    func index(at time: Double) -> Int {
        guard !starts.isEmpty else { return 0 }
        if time <= starts[0] { return 0 }
        var low: Int = 0
        var high: Int = starts.count - 1
        var answer: Int = 0
        while low <= high {
            let mid: Int = (low + high) / 2
            if starts[mid] <= time {
                answer = mid
                low = mid + 1
            } else {
                high = mid - 1
            }
        }
        return answer
    }

    static func load(itemID: String, voice: NarrationVoice, bundle: Bundle = .main) -> NarrationTiming? {
        let base: String = "\(itemID)-\(voice.rawValue).align"
        let subdirectories: [String?] = ["Content/audio", "audio", "Resources/Content/audio", nil]
        for subdirectory in subdirectories {
            guard let url = bundle.url(forResource: base, withExtension: "json", subdirectory: subdirectory) else {
                continue
            }
            guard let data = try? Data(contentsOf: url) else { continue }
            guard let decoded = try? JSONDecoder().decode(NarrationTiming.self, from: data) else { continue }
            return decoded
        }
        return nil
    }
}
