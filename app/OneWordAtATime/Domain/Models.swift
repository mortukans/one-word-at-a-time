// Models.swift — shared value types. This file is the contract between the data layer,
// the reader engine and the UI. Keep it free of SwiftUI and of any I/O.

import Foundation

// MARK: Catalog (bundled, read-only)

struct CatalogCategory: Identifiable, Codable, Hashable {
    let id: String            // "short-stories"
    let name: String          // "Short Stories"
    let blurb: String         // 1–2 line literary description
    let sortOrder: Int
    /// Content language ("en", "lv", "ru"). Absent in older manifests → treated as English.
    var language: String? = nil

    /// The language this category belongs to, defaulting to English when unspecified.
    var languageCode: String { language ?? "en" }
}

struct CatalogItem: Identifiable, Codable, Hashable {
    let id: String            // stable across releases, e.g. "short-stories-last-train-home"
    let categoryId: String
    let title: String
    let author: String
    let summary: String
    let language: String
    let sourceType: String    // "original"
    let license: String
    let sourceUrl: String?
    let contentFile: String   // file name inside Resources/Content/texts
    let contentVersion: Int   // bump when the body changes; invalidates saved progress
    let featured: Bool
    let sortOrder: Int
}

/// catalog.json root.
struct CatalogManifest: Codable {
    let version: Int
    let categories: [CatalogCategory]
    let items: [CatalogItem]
}

// MARK: User content

struct UserText: Identifiable, Codable, Hashable {
    var id: UUID
    var title: String
    var body: String
    var createdAt: Date
    var updatedAt: Date
    var lastOpenedAt: Date?
    /// Incremented whenever `body` changes (not on rename). Progress saved for an older revision is discarded.
    var contentRevision: Int
    var sourceFileName: String?
}

struct ReadingProgress: Codable, Hashable {
    var contentKey: String
    var contentRevision: Int
    /// Index of the first token of the group to show on resume (conservative: replays a partly seen group).
    var resumeWordIndex: Int
    var tokenCountAtSave: Int
    var isCompleted: Bool
    var lastReadAt: Date
    var accumulatedReadSeconds: Double

    /// 0...1. Completed counts as 1.
    var fraction: Double {
        if isCompleted { return 1 }
        guard tokenCountAtSave > 0 else { return 0 }
        return min(max(Double(resumeWordIndex) / Double(tokenCountAtSave), 0), 1)
    }
    var isStarted: Bool { isCompleted || resumeWordIndex > 0 }
}

// MARK: Content identity

enum ContentKey {
    static func builtIn(_ id: String) -> String { "built-in:\(id)" }
    static func user(_ id: UUID) -> String { "user:\(id.uuidString)" }
    static func builtInID(from key: String) -> String? {
        key.hasPrefix("built-in:") ? String(key.dropFirst("built-in:".count)) : nil
    }
    static func userID(from key: String) -> UUID? {
        key.hasPrefix("user:") ? UUID(uuidString: String(key.dropFirst("user:".count))) : nil
    }
}

/// Anything the reader can open: a bundled piece or a user text, resolved to its full body.
struct ReadableContent: Identifiable, Hashable {
    let key: String           // ContentKey
    let title: String
    let attribution: String   // author, or "Your text"
    let body: String
    let revision: Int
    var id: String { key }
}

// MARK: Preferences value types

enum ReaderTheme: String, CaseIterable, Identifiable, Codable {
    case system, light, dark, sepia
    var id: String { rawValue }
    var label: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        case .sepia: return "Sepia"
        }
    }
}

enum ReaderFontSize: String, CaseIterable, Identifiable, Codable {
    case small, medium, large
    var id: String { rawValue }
    var label: String {
        switch self {
        case .small: return "Small"
        case .medium: return "Medium"
        case .large: return "Large"
        }
    }
}

enum ReaderLimits {
    static let wpmRange: ClosedRange<Int> = 100...900
    static let wpmStep = 25
    static let wpmDefault = 250
    static let groupRange: ClosedRange<Int> = 1...5
    static let groupDefault = 1
    static let maxTextCharacters = 20_000
    static let warnTextCharacters = 18_000
    static let maxTitleCharacters = 100

    static func clampWPM(_ value: Int) -> Int {
        let stepped = Int((Double(value) / Double(wpmStep)).rounded()) * wpmStep
        return min(max(stepped, wpmRange.lowerBound), wpmRange.upperBound)
    }
    static func clampGroup(_ value: Int) -> Int {
        min(max(value, groupRange.lowerBound), groupRange.upperBound)
    }
}
