// NarrationStore.swift — on-demand narration audio: downloaded from GitHub Releases on first use
// and cached on the device. Only the mp3 is remote; the timing (.align.json) stays bundled, so the
// synced word view is ready instantly and only the audio needs the network the first time.

import Foundation

enum NarrationRemote {
    /// Bump this (and publish a matching `audio-<version>` GitHub release) whenever any recording
    /// changes. The version keys both the download URL and the on-device cache, so a bump forces a
    /// clean re-download and never serves a stale file.
    static let version: String = "v1"
    static let repoSlug: String = "mortukans/one-word-at-a-time"

    static func remoteURL(itemID: String, voice: NarrationVoice) -> URL? {
        let name: String = "\(itemID)-\(voice.rawValue).mp3"
        return URL(string: "https://github.com/\(repoSlug)/releases/download/audio-\(version)/\(name)")
    }
}

enum NarrationStore {
    private static func cacheDirectory() -> URL {
        let base: URL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("Narration/\(NarrationRemote.version)", isDirectory: true)
    }

    static func cachedURL(itemID: String, voice: NarrationVoice) -> URL {
        return cacheDirectory().appendingPathComponent("\(itemID)-\(voice.rawValue).mp3", isDirectory: false)
    }

    static func isCached(itemID: String, voice: NarrationVoice) -> Bool {
        return FileManager.default.fileExists(atPath: cachedURL(itemID: itemID, voice: voice).path)
    }

    /// The local file for `itemID`/`voice`, downloading it on first use. Throws on a bad URL or any
    /// network/HTTP failure (the caller shows a retry).
    static func ensureLocal(itemID: String, voice: NarrationVoice) async throws -> URL {
        let destination: URL = cachedURL(itemID: itemID, voice: voice)
        if FileManager.default.fileExists(atPath: destination.path) {
            return destination
        }
        guard let remote: URL = NarrationRemote.remoteURL(itemID: itemID, voice: voice) else {
            throw URLError(.badURL)
        }
        try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        let (tempURL, response): (URL, URLResponse) = try await URLSession.shared.download(from: remote)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        if FileManager.default.fileExists(atPath: destination.path) {
            try? FileManager.default.removeItem(at: destination)
        }
        try FileManager.default.moveItem(at: tempURL, to: destination)
        return destination
    }
}
