// AppModel.swift — the one object injected into the SwiftUI environment.

import Foundation
import Observation

@MainActor
@Observable
final class AppModel {
    let catalog: CatalogRepository
    let library: LibraryStore
    let preferences: Preferences
    let localization: Localization
    let quiz: QuizRepository

    init(catalog: CatalogRepository = CatalogRepository(), library: LibraryStore? = nil, preferences: Preferences? = nil, quiz: QuizRepository? = nil) {
        self.catalog = catalog
        self.quiz = quiz ?? QuizRepository()
        if let library {
            self.library = library
        } else {
            self.library = LibraryStore()
        }
        let resolvedPreferences: Preferences = preferences ?? Preferences()
        self.preferences = resolvedPreferences
        self.localization = Localization(preferences: resolvedPreferences)
    }

    /// Resolves any content key to something the reader can open. Nil when the item/text no
    /// longer exists or its body cannot be loaded.
    func readable(for key: String) -> ReadableContent? {
        if let itemID = ContentKey.builtInID(from: key) {
            guard let item = catalog.item(id: itemID) else {
                return nil
            }
            do {
                return try catalog.readable(item)
            } catch {
                return nil
            }
        }
        if let textID = ContentKey.userID(from: key) {
            guard let text = library.text(id: textID) else {
                return nil
            }
            return library.readable(text)
        }
        return nil
    }

    func title(for key: String) -> String? {
        if let itemID = ContentKey.builtInID(from: key) {
            return catalog.item(id: itemID)?.title
        }
        if let textID = ContentKey.userID(from: key) {
            return library.text(id: textID)?.title
        }
        return nil
    }

    /// Saved resume index for this content, honouring revision; 0 when none/stale/completed.
    func resumeIndex(for content: ReadableContent) -> Int {
        guard let saved = progress(for: content) else {
            return 0
        }
        if saved.isCompleted {
            return 0
        }
        return Tokenizer.currentIndex(max(0, saved.resumeWordIndex), savedCount: saved.tokenCountAtSave, in: content.body)
    }

    func progress(for content: ReadableContent) -> ReadingProgress? {
        return library.progress(for: content.key, revision: content.revision)
    }

    /// The "Continue reading" candidate: most recent in-progress item that still resolves.
    var continueReading: (content: ReadableContent, progress: ReadingProgress)? {
        for key in library.inProgressKeys() {
            guard let content = readable(for: key) else {
                continue
            }
            guard let saved = library.progress(for: key, revision: content.revision) else {
                continue
            }
            guard saved.isStarted, !saved.isCompleted else {
                continue
            }
            return (content: content, progress: saved)
        }
        return nil
    }

    /// Deletes texts, progress and bookmarks, then resets preferences. The bundled catalog stays.
    func resetAllUserData() throws {
        try library.deleteEverything()
        preferences.resetAll()
    }

    /// "1.0.0 (12)" from Bundle.main.
    nonisolated static var appVersionLabel: String {
        let info: [String: Any] = Bundle.main.infoDictionary ?? [:]
        let version: String = (info["CFBundleShortVersionString"] as? String) ?? "1.0.0"
        let build: String = (info["CFBundleVersion"] as? String) ?? "1"
        return "\(version) (\(build))"
    }
}
