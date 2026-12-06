// QuizRepository.swift — loads the bundled "What was it about?" quiz files on demand and caches them.
// A quiz lives at Resources/Content/quizzes/<catalogItemId>.quiz.json. User texts have no quiz.

import Foundation

@MainActor
final class QuizRepository {
    private let bundle: Bundle?
    /// itemID → loaded file (nil entry = looked up, none found/invalid).
    private var cache: [String: QuizFile?] = [:]

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    /// Test / preview seed: no bundle access, serves the given files.
    init(files: [QuizFile]) {
        self.bundle = nil
        for file in files {
            cache[file.catalogItemId] = file
        }
    }

    /// The quiz for a catalog item id, or nil if there is none or it cannot be decoded. Cached.
    func quiz(forItemID id: String) -> QuizFile? {
        if let cached = cache[id] {
            return cached
        }
        let loaded = loadFromBundle(itemID: id)
        cache[id] = loaded
        return loaded
    }

    /// The quiz for a content key, requiring the content version to match (a mismatch hides it).
    /// Only built-in content can have a quiz; user texts return nil.
    func quiz(forContentKey key: String, contentVersion: Int) -> QuizFile? {
        guard let itemID = ContentKey.builtInID(from: key) else {
            return nil
        }
        guard let file = quiz(forItemID: itemID) else {
            return nil
        }
        guard file.contentVersion == contentVersion else {
            return nil
        }
        return file
    }

    /// Lengths offerable for this content (empty ⇒ hide the "What was it about?" button).
    func availableLengths(forContentKey key: String, contentVersion: Int) -> [QuizLength] {
        guard let file = quiz(forContentKey: key, contentVersion: contentVersion) else {
            return []
        }
        return QuizPlanner.availableLengths(for: file)
    }

    func hasQuiz(forContentKey key: String, contentVersion: Int) -> Bool {
        return !availableLengths(forContentKey: key, contentVersion: contentVersion).isEmpty
    }

    // MARK: Private

    private func loadFromBundle(itemID: String) -> QuizFile? {
        guard let bundle else {
            return nil
        }
        let resource = "\(itemID).quiz"
        let subdirectories: [String?] = ["Content/quizzes", "quizzes", "Resources/Content/quizzes", nil]
        var url: URL? = nil
        for subdirectory in subdirectories {
            if let found = bundle.url(forResource: resource, withExtension: "json", subdirectory: subdirectory) {
                url = found
                break
            }
        }
        guard let fileURL = url else {
            return nil
        }
        do {
            let data = try Data(contentsOf: fileURL)
            let file = try JSONDecoder().decode(QuizFile.self, from: data)
            return file
        } catch {
            return nil
        }
    }
}
