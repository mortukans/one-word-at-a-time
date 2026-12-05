// DiscoverScreen.swift — S01, the primary home.
// One ScrollView with a LazyVStack: header, optional "Continue reading", featured hero,
// "A little something", the genre grid and "All reads". Search replaces the sections with results.

import SwiftUI

// MARK: - Sort

enum DiscoverSort: String, CaseIterable, Identifiable {
    case featured
    case shortest
    case alphabetical

    var id: String {
        return rawValue
    }

    var label: String {
        switch self {
        case .featured:
            return "Featured"
        case .shortest:
            return "Shortest first"
        case .alphabetical:
            return "Alphabetical"
        }
    }

    /// Featured: featured pieces first, then catalog order. The sorts are stable.
    func apply(to items: [CatalogItem], catalog: CatalogRepository) -> [CatalogItem] {
        switch self {
        case .featured:
            let first: [CatalogItem] = items.filter { (item: CatalogItem) -> Bool in item.featured }
            let rest: [CatalogItem] = items.filter { (item: CatalogItem) -> Bool in !item.featured }
            return first + rest
        case .shortest:
            return DiscoverSort.sortedByLength(items, catalog: catalog)
        case .alphabetical:
            return DiscoverSort.sortedByTitle(items)
        }
    }

    static func sortedByLength(_ items: [CatalogItem], catalog: CatalogRepository) -> [CatalogItem] {
        var counts: [String: Int] = [:]
        for item in items {
            counts[item.id] = catalog.wordCount(for: item)
        }
        return items.sorted { (a: CatalogItem, b: CatalogItem) -> Bool in
            let countA: Int = counts[a.id] ?? 0
            let countB: Int = counts[b.id] ?? 0
            if countA != countB {
                return countA < countB
            }
            return a.title.localizedCaseInsensitiveCompare(b.title) == ComparisonResult.orderedAscending
        }
    }

    static func sortedByTitle(_ items: [CatalogItem]) -> [CatalogItem] {
        return items.sorted { (a: CatalogItem, b: CatalogItem) -> Bool in
            let order: ComparisonResult = a.title.localizedCaseInsensitiveCompare(b.title)
            if order != ComparisonResult.orderedSame {
                return order == ComparisonResult.orderedAscending
            }
            return a.id < b.id
        }
    }
}

// MARK: - Screen

struct DiscoverScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(AppRouter.self) private var router
    @Environment(Localization.self) private var loc
    @Environment(\.tide) private var tide

    @State private var query: String = ""
    @State private var isSearching: Bool = false
    @State private var searchedQuery: String = ""
    @State private var results: [CatalogItem] = []
    @State private var sort: DiscoverSort = DiscoverSort.featured
    @State private var showsAllReads: Bool = false
    @State private var showsOpenError: Bool = false

    init() {}

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                content
            }
            .padding(.bottom, TideSpace.xl)
        }
        .scrollDismissesKeyboard(.immediately)
        .background(tide.background.ignoresSafeArea())
        .navigationTitle(loc("Discover"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // The headline below is the visible title; "Discover" stays the back-button label.
            ToolbarItem(placement: .principal) {
                Color.clear
                    .frame(width: 1, height: 1)
                    .accessibilityHidden(true)
            }
        }
        // Opaque bar: nothing scrolls unbacked behind the status bar.
        .toolbarBackground(tide.background, for: .navigationBar)
        .toolbarBackground(Visibility.visible, for: .navigationBar)
        .safeAreaInset(edge: .top, spacing: 0) {
            // The one search field: shown only after the round search button is pressed.
            if isSearching {
                DiscoverSearchBar(query: $query, onCancel: endSearch)
            }
        }
        .task(id: query) {
            await runSearch()
        }
        .alert(loc("This piece could not be opened."), isPresented: $showsOpenError) {
            Button(loc("OK"), role: .cancel) {}
        } message: {
            Text(verbatim: loc("Please try another one."))
        }
    }

    /// Active content language code ("en", "lv", "ru").
    private var lang: String { loc.language.catalogCode }

    // MARK: Content

    @ViewBuilder
    private var content: some View {
        if model.catalog.loadError != nil {
            DiscoverHeader(onSearch: nil)
            DiscoverCatalogUnavailable(onOpenLibrary: openLibrary)
        } else if trimmedQuery.isEmpty {
            browse
        } else {
            DiscoverSearchResults(
                results: results,
                isPending: searchedQuery != trimmedQuery
            )
        }
    }

    @ViewBuilder
    private var browse: some View {
        DiscoverHeader(onSearch: searchAction)
        continueSection
        heroSection
        DiscoverLittleSomething(items: littleSomethingItems)
            .padding(.top, TideSpace.xxl)
        DiscoverGenres(categories: model.catalog.categories(language: lang), onOpen: openCategory)
            .padding(.top, TideSpace.xxl)
        DiscoverAllReads(
            items: sort.apply(to: model.catalog.items(language: lang), catalog: model.catalog),
            sort: $sort,
            showsAll: $showsAllReads
        )
        .padding(.top, TideSpace.xxl)
    }

    @ViewBuilder
    private var continueSection: some View {
        if let candidate = model.continueReading {
            DiscoverContinueCard(
                title: candidate.content.title,
                fraction: candidate.progress.fraction,
                action: { resume(candidate.content) }
            )
            .padding(.horizontal, TideSpace.screenMargin)
            .padding(.top, 20)
        }
    }

    @ViewBuilder
    private var heroSection: some View {
        if let item: CatalogItem = heroItem {
            DiscoverHero(item: item, onRead: { read(item) })
                .padding(.horizontal, TideSpace.screenMargin)
                .padding(.top, 20)
        }
    }

    // MARK: Data

    private var trimmedQuery: String {
        return query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var heroItem: CatalogItem? {
        if let featured: CatalogItem = model.catalog.featured(language: lang).first {
            return featured
        }
        return model.catalog.items(language: lang).first
    }

    private var littleSomethingItems: [CatalogItem] {
        let day: Int = CatalogRepository.dayIndex()
        return model.catalog.littleSomething(day: day, count: 4, language: lang)
    }

    // MARK: Actions

    /// Nil while the search field is already showing, which hides the round search button.
    private var searchAction: (() -> Void)? {
        if isSearching {
            return nil
        }
        let action: () -> Void = beginSearch
        return action
    }

    private func beginSearch() {
        isSearching = true
    }

    private func endSearch() {
        query = ""
        isSearching = false
    }

    private func openLibrary() {
        router.tab = AppTab.library
    }

    private func openCategory(_ categoryID: String) {
        router.push(Route.category(categoryID))
    }

    private func resume(_ content: ReadableContent) {
        router.openReader(content, model: model)
    }

    /// "Read now": straight into the reader, resuming if there is saved progress.
    private func read(_ item: CatalogItem) {
        do {
            let content: ReadableContent = try model.catalog.readable(item)
            router.openReader(content, model: model)
        } catch {
            showsOpenError = true
        }
    }

    /// Debounced on-device search (about 250 ms after the last keystroke).
    @MainActor
    private func runSearch() async {
        let needle: String = trimmedQuery
        if needle.isEmpty {
            results = []
            searchedQuery = ""
            return
        }
        do {
            try await Task.sleep(nanoseconds: 250_000_000)
        } catch {
            return
        }
        if Task.isCancelled {
            return
        }
        results = model.catalog.search(needle, language: lang)
        searchedQuery = needle
    }
}
