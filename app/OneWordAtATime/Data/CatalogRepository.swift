// CatalogRepository.swift — read-only access to the bundled catalog (manifest + text bodies).

import Foundation

enum CatalogError: Error, Equatable {
    case manifestMissing
    case manifestInvalid(String)
    case bodyMissing(String)
    case bodyEmpty(String)
}

final class CatalogRepository {
    /// Sorted by `sortOrder`.
    let categories: [CatalogCategory]
    /// Sorted by the categories' order, then by `sortOrder`.
    let items: [CatalogItem]
    /// Non-nil when the manifest could not be loaded (the arrays are then empty).
    let loadError: CatalogError?

    private let bundle: Bundle?
    private let presetBodies: [String: String]?
    private let itemsByID: [String: CatalogItem]
    private let categoriesByID: [String: CatalogCategory]
    private let itemsByCategory: [String: [CatalogItem]]

    private let lock: NSLock = NSLock()
    private var bodyCache: [String: String] = [:]
    private var wordCountCache: [String: Int] = [:]

    // MARK: Init

    /// Loads catalog.json from the bundle. Text files are looked up lazily by `contentFile` name.
    convenience init(bundle: Bundle = .main) {
        switch CatalogRepository.loadManifest(from: bundle) {
        case .success(let manifest):
            self.init(manifest: manifest, loadError: nil, bundle: bundle, presetBodies: nil)
        case .failure(let error):
            self.init(manifest: nil, loadError: error, bundle: bundle, presetBodies: nil)
        }
    }

    /// For tests and previews: bodies keyed by item id.
    convenience init(manifest: CatalogManifest, bodies: [String: String]) {
        self.init(manifest: manifest, loadError: nil, bundle: nil, presetBodies: bodies)
    }

    private init(manifest: CatalogManifest?, loadError: CatalogError?, bundle: Bundle?, presetBodies: [String: String]?) {
        let rawCategories: [CatalogCategory] = manifest?.categories ?? []
        let rawItems: [CatalogItem] = manifest?.items ?? []

        let sortedCategories: [CatalogCategory] = rawCategories.sorted { (a: CatalogCategory, b: CatalogCategory) -> Bool in
            if a.sortOrder != b.sortOrder { return a.sortOrder < b.sortOrder }
            return a.id < b.id
        }

        var categoryRank: [String: Int] = [:]
        var categoryLookup: [String: CatalogCategory] = [:]
        for (index, category) in sortedCategories.enumerated() {
            if categoryLookup[category.id] == nil {
                categoryLookup[category.id] = category
                categoryRank[category.id] = index
            }
        }

        let sortedItems: [CatalogItem] = rawItems.sorted { (a: CatalogItem, b: CatalogItem) -> Bool in
            let rankA: Int = categoryRank[a.categoryId] ?? Int.max
            let rankB: Int = categoryRank[b.categoryId] ?? Int.max
            if rankA != rankB { return rankA < rankB }
            if a.sortOrder != b.sortOrder { return a.sortOrder < b.sortOrder }
            return a.id < b.id
        }

        var itemLookup: [String: CatalogItem] = [:]
        var grouped: [String: [CatalogItem]] = [:]
        for item in sortedItems {
            if itemLookup[item.id] == nil {
                itemLookup[item.id] = item
            }
            grouped[item.categoryId, default: []].append(item)
        }

        self.categories = sortedCategories
        self.items = sortedItems
        self.loadError = loadError
        self.bundle = bundle
        self.presetBodies = presetBodies
        self.itemsByID = itemLookup
        self.categoriesByID = categoryLookup
        self.itemsByCategory = grouped
    }

    // MARK: Lookup

    func item(id: String) -> CatalogItem? {
        return itemsByID[id]
    }

    func category(id: String) -> CatalogCategory? {
        return categoriesByID[id]
    }

    func items(in categoryId: String) -> [CatalogItem] {
        return itemsByCategory[categoryId] ?? []
    }

    var featured: [CatalogItem] {
        return items.filter { (item: CatalogItem) -> Bool in item.featured }
    }

    // MARK: Language-scoped access

    /// Categories belonging to `language` (by `languageCode`), in display order.
    func categories(language: String) -> [CatalogCategory] {
        return categories.filter { (category: CatalogCategory) -> Bool in category.languageCode == language }
    }

    /// All items in `language`, in display order.
    func items(language: String) -> [CatalogItem] {
        return items.filter { (item: CatalogItem) -> Bool in item.language == language }
    }

    /// Featured items in `language`.
    func featured(language: String) -> [CatalogItem] {
        return items.filter { (item: CatalogItem) -> Bool in item.featured && item.language == language }
    }

    /// Languages that actually have at least one item, in first-appearance order.
    var availableLanguages: [String] {
        var seen: Set<String> = []
        var result: [String] = []
        for item in items where !seen.contains(item.language) {
            seen.insert(item.language)
            result.append(item.language)
        }
        return result
    }

    // MARK: Bodies

    /// Cached. Normalises CRLF/CR to LF, strips a BOM and trims trailing whitespace.
    func body(for item: CatalogItem) throws -> String {
        lock.lock()
        let cached: String? = bodyCache[item.id]
        lock.unlock()
        if let cached {
            return cached
        }

        let raw: String
        if let presetBodies {
            guard let preset = presetBodies[item.id] else {
                throw CatalogError.bodyMissing(item.id)
            }
            raw = preset
        } else if let bundle {
            guard let loaded = CatalogRepository.loadBodyText(fileName: item.contentFile, from: bundle) else {
                throw CatalogError.bodyMissing(item.id)
            }
            raw = loaded
        } else {
            throw CatalogError.bodyMissing(item.id)
        }

        let normalized: String = CatalogRepository.normalize(raw)
        guard !normalized.isEmpty else {
            throw CatalogError.bodyEmpty(item.id)
        }

        lock.lock()
        bodyCache[item.id] = normalized
        lock.unlock()
        return normalized
    }

    /// Cached, via `Tokenizer.wordCount`; 0 when the body cannot be loaded.
    func wordCount(for item: CatalogItem) -> Int {
        lock.lock()
        let cached: Int? = wordCountCache[item.id]
        lock.unlock()
        if let cached {
            return cached
        }

        let text: String
        do {
            text = try body(for: item)
        } catch {
            return 0
        }
        let count: Int = Tokenizer.wordCount(text)

        lock.lock()
        wordCountCache[item.id] = count
        lock.unlock()
        return count
    }

    func readable(_ item: CatalogItem) throws -> ReadableContent {
        let text: String = try body(for: item)
        return ReadableContent(
            key: ContentKey.builtIn(item.id),
            title: item.title,
            attribution: item.author,
            body: text,
            revision: item.contentVersion
        )
    }

    // MARK: Daily selection

    /// "A little something": `count` items chosen deterministically from `day`
    /// (days since a reference date). Stable for a given day, no repeats.
    func littleSomething(day: Int, count: Int = 4) -> [CatalogItem] {
        return CatalogRepository.pick(from: items, day: day, count: count)
    }

    /// Daily selection drawn only from `language`.
    func littleSomething(day: Int, count: Int = 4, language: String) -> [CatalogItem] {
        return CatalogRepository.pick(from: items(language: language), day: day, count: count)
    }

    private static func pick(from source: [CatalogItem], day: Int, count: Int) -> [CatalogItem] {
        let wanted: Int = max(0, min(count, source.count))
        guard wanted > 0 else { return [] }

        var pool: [CatalogItem] = source
        var state: UInt64 = UInt64(bitPattern: Int64(day)) &* 0x2545F4914F6CDD1D &+ 0x9E3779B97F4A7C15
        var result: [CatalogItem] = []
        result.reserveCapacity(wanted)

        // Partial Fisher–Yates shuffle driven by a fixed SplitMix64 sequence.
        var position: Int = 0
        while position < wanted {
            let remaining: Int = pool.count - position
            let random: UInt64 = CatalogRepository.nextRandom(&state)
            let offset: Int = Int(random % UInt64(remaining))
            let chosen: Int = position + offset
            if chosen != position {
                pool.swapAt(position, chosen)
            }
            result.append(pool[position])
            position += 1
        }
        return result
    }

    /// Whole days between the reference date (1 Jan 2001) and `date` in `calendar`.
    /// Convenience for callers of `littleSomething(day:count:)`.
    static func dayIndex(for date: Date = Date(), calendar: Calendar = Calendar.current) -> Int {
        let reference: Date = Date(timeIntervalSinceReferenceDate: 0)
        let from: Date = calendar.startOfDay(for: reference)
        let to: Date = calendar.startOfDay(for: date)
        let components: DateComponents = calendar.dateComponents([.day], from: from, to: to)
        return components.day ?? 0
    }

    // MARK: Search

    /// Case- and diacritic-insensitive search over title, author, category name and full body.
    /// Title matches come first, then author/category matches, then body-only matches.
    func search(_ query: String) -> [CatalogItem] {
        return search(query, in: items)
    }

    /// Search scoped to a single content language.
    func search(_ query: String, language: String) -> [CatalogItem] {
        return search(query, in: items(language: language))
    }

    private func search(_ query: String, in pool: [CatalogItem]) -> [CatalogItem] {
        let needle: String = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return [] }

        var titleMatches: [CatalogItem] = []
        var metadataMatches: [CatalogItem] = []
        var bodyMatches: [CatalogItem] = []

        for item in pool {
            if CatalogRepository.contains(item.title, needle) {
                titleMatches.append(item)
                continue
            }
            if CatalogRepository.contains(item.author, needle) {
                metadataMatches.append(item)
                continue
            }
            if let categoryName = categoriesByID[item.categoryId]?.name, CatalogRepository.contains(categoryName, needle) {
                metadataMatches.append(item)
                continue
            }
            let text: String
            do {
                text = try body(for: item)
            } catch {
                continue
            }
            if CatalogRepository.contains(text, needle) {
                bodyMatches.append(item)
            }
        }
        return titleMatches + metadataMatches + bodyMatches
    }

    // MARK: Helpers

    private static func contains(_ haystack: String, _ needle: String) -> Bool {
        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        return haystack.range(of: needle, options: options, range: nil, locale: nil) != nil
    }

    private static func nextRandom(_ state: inout UInt64) -> UInt64 {
        state = state &+ 0x9E3779B97F4A7C15
        var z: UInt64 = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    static func normalize(_ raw: String) -> String {
        var text: String = raw
        if let first = text.unicodeScalars.first, first.value == 0xFEFF {
            text.unicodeScalars.removeFirst()
        }
        text = text.replacingOccurrences(of: "\r\n", with: "\n")
        text = text.replacingOccurrences(of: "\r", with: "\n")
        let whitespace: CharacterSet = CharacterSet.whitespacesAndNewlines
        while let last = text.unicodeScalars.last, whitespace.contains(last) {
            text.unicodeScalars.removeLast()
        }
        return text
    }

    private static func loadManifest(from bundle: Bundle) -> Result<CatalogManifest, CatalogError> {
        let subdirectories: [String?] = ["Content", "Resources/Content", nil]
        var manifestURL: URL? = nil
        for subdirectory in subdirectories {
            if let url = bundle.url(forResource: "catalog", withExtension: "json", subdirectory: subdirectory) {
                manifestURL = url
                break
            }
        }
        guard let url = manifestURL else {
            return .failure(CatalogError.manifestMissing)
        }
        do {
            let data: Data = try Data(contentsOf: url)
            let manifest: CatalogManifest = try JSONDecoder().decode(CatalogManifest.self, from: data)
            return .success(manifest)
        } catch {
            return .failure(CatalogError.manifestInvalid(String(describing: error)))
        }
    }

    private static func loadBodyText(fileName: String, from bundle: Bundle) -> String? {
        let lastComponent: String = (fileName as NSString).lastPathComponent
        let baseName: String = (lastComponent as NSString).deletingPathExtension
        let rawExtension: String = (lastComponent as NSString).pathExtension
        let fileExtension: String = rawExtension.isEmpty ? "txt" : rawExtension
        guard !baseName.isEmpty else { return nil }

        let subdirectories: [String?] = ["Content/texts", "texts", "Resources/Content/texts", nil]
        for subdirectory in subdirectories {
            guard let url = bundle.url(forResource: baseName, withExtension: fileExtension, subdirectory: subdirectory) else {
                continue
            }
            guard let data = try? Data(contentsOf: url) else {
                continue
            }
            if let text = String(data: data, encoding: .utf8) {
                return text
            }
        }
        return nil
    }
}
