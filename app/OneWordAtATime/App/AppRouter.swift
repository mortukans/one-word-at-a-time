// AppRouter.swift — navigation contract shared by every screen.
// Screens never present each other directly: they push a Route or ask the router to open the reader.

import SwiftUI

/// Pushed inside a tab's NavigationStack. RootView registers one navigationDestination(for: Route.self).
enum Route: Hashable {
    case category(String)          // CatalogCategory.id   → CategoryScreen(categoryID:)
    case item(String)              // CatalogItem.id       → ContentDetailScreen(itemID:)
    case editor(UUID?)             // nil = new text       → TextEditorScreen(textID:)
    case howItWorks                //                      → HowItWorksScreen()
}

/// One reader presentation. A new id every time so fullScreenCover re-presents cleanly.
struct ReaderRequest: Identifiable, Hashable {
    let id = UUID()
    let content: ReadableContent
    /// Token index to start from (already resolved: 0 for "from beginning").
    let startIndex: Int
    /// Reading seconds accumulated in earlier sessions for this content (0 when starting over).
    let priorReadSeconds: Double
}

@MainActor @Observable final class AppRouter {
    var tab: AppTab = .discover
    var discoverPath: [Route] = []
    var libraryPath: [Route] = []
    var settingsPath: [Route] = []
    /// Non-nil while the immersive reader is on screen (RootView presents it with fullScreenCover(item:)).
    var reader: ReaderRequest?

    /// Push onto the stack of the tab that is currently selected.
    func push(_ route: Route) {
        switch tab {
        case .discover: discoverPath.append(route)
        case .library: libraryPath.append(route)
        case .settings: settingsPath.append(route)
        }
    }

    /// Pop the top route of the current tab (no-op at the root).
    func pop() {
        switch tab {
        case .discover: if !discoverPath.isEmpty { discoverPath.removeLast() }
        case .library: if !libraryPath.isEmpty { libraryPath.removeLast() }
        case .settings: if !settingsPath.isEmpty { settingsPath.removeLast() }
        }
    }

    /// Open the reader. `fromBeginning` ignores saved progress (the caller confirms with the user first).
    func openReader(_ content: ReadableContent, model: AppModel, fromBeginning: Bool = false) {
        let saved = fromBeginning ? nil : model.progress(for: content)
        let completed = saved?.isCompleted ?? false
        let start = (saved == nil || completed) ? 0 : model.resumeIndex(for: content)
        let prior = (saved == nil || completed) ? 0 : (saved?.accumulatedReadSeconds ?? 0)
        if let id = ContentKey.userID(from: content.key) { model.library.markOpened(id: id) }
        reader = ReaderRequest(content: content, startIndex: start, priorReadSeconds: prior)
    }

    func closeReader() { reader = nil }

    /// After "Delete all my texts and progress": back to a clean Discover.
    func resetNavigation() {
        discoverPath = []
        libraryPath = []
        settingsPath = []
        reader = nil
        tab = .discover
    }
}
