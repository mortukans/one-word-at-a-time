import XCTest
@testable import OneWordAtATime

final class CatalogRepositoryTests: XCTestCase {
    // MARK: Fixture

    private func makeItem(
        id: String,
        category: String,
        title: String,
        author: String = "One Word at a Time Originals",
        version: Int = 1,
        featured: Bool = false,
        sortOrder: Int
    ) -> CatalogItem {
        return CatalogItem(
            id: id,
            categoryId: category,
            title: title,
            author: author,
            summary: "Summary of \(title)",
            language: "en",
            sourceType: "original",
            license: "Original content - rights retained by publisher",
            sourceUrl: nil,
            contentFile: "\(id).txt",
            contentVersion: version,
            featured: featured,
            sortOrder: sortOrder
        )
    }

    /// Deliberately declared out of order to prove the repository sorts.
    private func makeManifest() -> CatalogManifest {
        let categories: [CatalogCategory] = [
            CatalogCategory(id: "poems", name: "Po\u{00E9}sie", blurb: "Short verse.", sortOrder: 2),
            CatalogCategory(id: "stories", name: "Short Stories", blurb: "Small worlds.", sortOrder: 1),
            CatalogCategory(id: "essays", name: "Essays", blurb: "Quiet thinking.", sortOrder: 3)
        ]
        let items: [CatalogItem] = [
            makeItem(id: "poems-tide", category: "poems", title: "Tide", sortOrder: 2),
            makeItem(id: "essays-quiet", category: "essays", title: "On Quiet", author: "Zo\u{00EB} Marsh", sortOrder: 1),
            makeItem(id: "stories-train", category: "stories", title: "The Last Train Home", version: 3, featured: true, sortOrder: 2),
            makeItem(id: "stories-cafe", category: "stories", title: "Caf\u{00E9} Nights", sortOrder: 1),
            makeItem(id: "poems-lantern", category: "poems", title: "Lantern", sortOrder: 1),
            makeItem(id: "essays-missing", category: "essays", title: "Missing Body", sortOrder: 2),
            makeItem(id: "essays-blank", category: "essays", title: "Blank Body", sortOrder: 3)
        ]
        return CatalogManifest(version: 1, categories: categories, items: items)
    }

    private func makeBodies() -> [String: String] {
        return [
            "poems-tide": "The water returns, patient as breath.",
            "essays-quiet": "Silence is a kind of attention.",
            "stories-train": "\u{FEFF}She ran for the platform.\r\nThe doors were closing.\r\n\r\n   ",
            "stories-cafe": "A na\u{00EF}ve waiter spilled the espresso.",
            "poems-lantern": "A small light carried through rain.",
            "essays-blank": "  \n\t\r\n "
        ]
    }

    private func makeRepository() -> CatalogRepository {
        return CatalogRepository(manifest: makeManifest(), bodies: makeBodies())
    }

    // MARK: Ordering and lookup

    func testCategoriesAndItemsAreSorted() {
        let repository = makeRepository()
        XCTAssertNil(repository.loadError)
        XCTAssertEqual(repository.categories.map { $0.id }, ["stories", "poems", "essays"])
        XCTAssertEqual(repository.items.map { $0.id }, [
            "stories-cafe", "stories-train",
            "poems-lantern", "poems-tide",
            "essays-quiet", "essays-missing", "essays-blank"
        ])
    }

    func testLookup() {
        let repository = makeRepository()
        XCTAssertEqual(repository.item(id: "poems-tide")?.title, "Tide")
        XCTAssertNil(repository.item(id: "nope"))
        XCTAssertEqual(repository.category(id: "stories")?.name, "Short Stories")
        XCTAssertNil(repository.category(id: "nope"))
    }

    func testItemsInCategory() {
        let repository = makeRepository()
        XCTAssertEqual(repository.items(in: "stories").map { $0.id }, ["stories-cafe", "stories-train"])
        XCTAssertEqual(repository.items(in: "poems").map { $0.id }, ["poems-lantern", "poems-tide"])
        XCTAssertEqual(repository.items(in: "nope"), [])
    }

    func testFeatured() {
        let repository = makeRepository()
        XCTAssertEqual(repository.featured.map { $0.id }, ["stories-train"])
    }

    // MARK: Bodies

    func testBodyIsNormalized() throws {
        let repository = makeRepository()
        let item: CatalogItem = try XCTUnwrap(repository.item(id: "stories-train"))
        let body: String = try repository.body(for: item)
        XCTAssertEqual(body, "She ran for the platform.\nThe doors were closing.")
        // Cached value is identical on a second read.
        XCTAssertEqual(try repository.body(for: item), body)
    }

    func testMissingBodyThrows() throws {
        let repository = makeRepository()
        let item: CatalogItem = try XCTUnwrap(repository.item(id: "essays-missing"))
        XCTAssertThrowsError(try repository.body(for: item)) { error in
            XCTAssertEqual(error as? CatalogError, CatalogError.bodyMissing("essays-missing"))
        }
        XCTAssertThrowsError(try repository.readable(item))
        XCTAssertEqual(repository.wordCount(for: item), 0)
    }

    func testEmptyBodyThrows() throws {
        let repository = makeRepository()
        let item: CatalogItem = try XCTUnwrap(repository.item(id: "essays-blank"))
        XCTAssertThrowsError(try repository.body(for: item)) { error in
            XCTAssertEqual(error as? CatalogError, CatalogError.bodyEmpty("essays-blank"))
        }
        XCTAssertEqual(repository.wordCount(for: item), 0)
    }

    func testWordCountIsPositiveAndStable() throws {
        let repository = makeRepository()
        let item: CatalogItem = try XCTUnwrap(repository.item(id: "poems-tide"))
        let first: Int = repository.wordCount(for: item)
        XCTAssertGreaterThan(first, 0)
        XCTAssertEqual(repository.wordCount(for: item), first)
        let body: String = try repository.body(for: item)
        XCTAssertEqual(first, Tokenizer.wordCount(body))
    }

    func testReadable() throws {
        let repository = makeRepository()
        let item: CatalogItem = try XCTUnwrap(repository.item(id: "stories-train"))
        let content: ReadableContent = try repository.readable(item)
        XCTAssertEqual(content.key, "built-in:stories-train")
        XCTAssertEqual(content.title, "The Last Train Home")
        XCTAssertEqual(content.attribution, "One Word at a Time Originals")
        XCTAssertEqual(content.revision, 3)
        XCTAssertEqual(content.body, "She ran for the platform.\nThe doors were closing.")
    }

    // MARK: Search

    func testSearchEmptyQueryReturnsNothing() {
        let repository = makeRepository()
        XCTAssertEqual(repository.search(""), [])
        XCTAssertEqual(repository.search("   \n"), [])
    }

    func testSearchByTitleIgnoringCaseAndDiacritics() {
        let repository = makeRepository()
        XCTAssertEqual(repository.search("cafe").map { $0.id }, ["stories-cafe"])
        XCTAssertEqual(repository.search("CAF\u{00C9}").map { $0.id }, ["stories-cafe"])
        XCTAssertEqual(repository.search("last train").map { $0.id }, ["stories-train"])
    }

    func testSearchByAuthor() {
        let repository = makeRepository()
        XCTAssertEqual(repository.search("zoe").map { $0.id }, ["essays-quiet"])
    }

    func testSearchByCategoryName() {
        let repository = makeRepository()
        XCTAssertEqual(repository.search("poesie").map { $0.id }, ["poems-lantern", "poems-tide"])
    }

    func testSearchByBody() {
        let repository = makeRepository()
        XCTAssertEqual(repository.search("NAIVE").map { $0.id }, ["stories-cafe"])
        XCTAssertEqual(repository.search("patient as breath").map { $0.id }, ["poems-tide"])
    }

    func testSearchWithNoMatch() {
        let repository = makeRepository()
        XCTAssertEqual(repository.search("xylophone"), [])
    }

    func testSearchRanksTitleMatchesBeforeBodyMatches() {
        let categories: [CatalogCategory] = [
            CatalogCategory(id: "c", name: "Category", blurb: "Blurb", sortOrder: 1)
        ]
        let items: [CatalogItem] = [
            makeItem(id: "a-body", category: "c", title: "First", sortOrder: 1),
            makeItem(id: "b-title", category: "c", title: "A Lantern", sortOrder: 2)
        ]
        let repository = CatalogRepository(
            manifest: CatalogManifest(version: 1, categories: categories, items: items),
            bodies: ["a-body": "She lit the lantern.", "b-title": "Nothing relevant here."]
        )
        XCTAssertEqual(repository.search("lantern").map { $0.id }, ["b-title", "a-body"])
    }

    // MARK: A little something

    func testLittleSomethingIsDeterministicWithoutRepeats() {
        let repository = makeRepository()
        for day in 0..<60 {
            let first: [CatalogItem] = repository.littleSomething(day: day)
            let second: [CatalogItem] = repository.littleSomething(day: day)
            XCTAssertEqual(first, second, "Selection must be stable for day \(day)")
            XCTAssertEqual(first.count, 4)
            XCTAssertEqual(Set(first.map { $0.id }).count, 4, "No repeats on day \(day)")
        }
    }

    func testLittleSomethingIsStableAcrossRepositoryInstances() {
        let a = makeRepository()
        let b = makeRepository()
        XCTAssertEqual(a.littleSomething(day: 9_500).map { $0.id }, b.littleSomething(day: 9_500).map { $0.id })
    }

    func testLittleSomethingVariesBetweenDays() {
        let repository = makeRepository()
        var distinct: Set<[String]> = []
        for day in 0..<30 {
            distinct.insert(repository.littleSomething(day: day).map { $0.id })
        }
        XCTAssertGreaterThan(distinct.count, 1)
    }

    func testLittleSomethingHandlesEdgeCounts() {
        let repository = makeRepository()
        XCTAssertEqual(repository.littleSomething(day: 1, count: 0), [])
        XCTAssertEqual(repository.littleSomething(day: 1, count: -3), [])
        let all: [CatalogItem] = repository.littleSomething(day: 1, count: 100)
        XCTAssertEqual(all.count, repository.items.count)
        XCTAssertEqual(Set(all.map { $0.id }).count, repository.items.count)
        XCTAssertEqual(repository.littleSomething(day: -12).count, 4)

        let empty = CatalogRepository(manifest: CatalogManifest(version: 1, categories: [], items: []), bodies: [:])
        XCTAssertEqual(empty.littleSomething(day: 3), [])
    }

    // MARK: Real bundle

    func testBundledCatalogIsCompleteAndValid() throws {
        let repository = CatalogRepository(bundle: Bundle.main)
        XCTAssertNil(repository.loadError, "catalog.json failed to load: \(String(describing: repository.loadError))")

        // 12 English categories, plus the Latvian and Russian starter categories.
        XCTAssertEqual(repository.categories(language: "en").count, 12)
        XCTAssertGreaterThanOrEqual(repository.categories.count, 12)
        XCTAssertGreaterThanOrEqual(repository.items.count, 36)
        XCTAssertGreaterThanOrEqual(repository.items(language: "en").count, 36)

        let categoryIDs: [String] = repository.categories.map { $0.id }
        XCTAssertEqual(Set(categoryIDs).count, categoryIDs.count, "Category ids must be unique")

        let itemIDs: [String] = repository.items.map { $0.id }
        XCTAssertEqual(Set(itemIDs).count, itemIDs.count, "Item ids must be unique")

        let contentFiles: [String] = repository.items.map { $0.contentFile }
        XCTAssertEqual(Set(contentFiles).count, contentFiles.count, "Each item needs its own content file")

        for category in repository.categories {
            XCTAssertFalse(category.name.isEmpty, "Category \(category.id) has no name")
            XCTAssertFalse(category.blurb.isEmpty, "Category \(category.id) has no blurb")
            XCTAssertGreaterThanOrEqual(repository.items(in: category.id).count, 3, "Category \(category.id) needs at least 3 items")
        }

        for item in repository.items {
            XCTAssertNotNil(repository.category(id: item.categoryId), "\(item.id) points at unknown category \(item.categoryId)")
            XCTAssertFalse(item.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "\(item.id) has no title")
            XCTAssertFalse(item.author.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "\(item.id) has no author")
            XCTAssertFalse(item.license.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "\(item.id) has no license")
            XCTAssertFalse(item.sourceType.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "\(item.id) has no sourceType")
            XCTAssertGreaterThanOrEqual(item.contentVersion, 1, "\(item.id) needs contentVersion >= 1")

            do {
                let body: String = try repository.body(for: item)
                XCTAssertFalse(body.isEmpty, "\(item.id) has an empty body")
            } catch {
                XCTFail("\(item.id) body failed to load: \(error)")
            }
            XCTAssertGreaterThan(repository.wordCount(for: item), 0, "\(item.id) has no words")

            let content: ReadableContent? = try? repository.readable(item)
            XCTAssertEqual(content?.key, ContentKey.builtIn(item.id))
        }

        XCTAssertFalse(repository.featured.isEmpty, "At least one item must be featured")
        XCTAssertEqual(repository.littleSomething(day: 0).count, 4)
    }
}
