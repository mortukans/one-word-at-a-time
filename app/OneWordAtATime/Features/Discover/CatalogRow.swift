// CatalogRow.swift — the shared list row for a bundled piece, plus the small formatting helpers
// the catalog screens share (reading time at the user's pace, word counts, saved progress).

import SwiftUI

// MARK: - Shared formatting

@MainActor
enum CatalogFormat {
    /// "4 min" / "under 1 min" at the user's current WPM.
    static func readingTime(for item: CatalogItem, model: AppModel) -> String {
        let words: Int = model.catalog.wordCount(for: item)
        return model.localization.readingTimeLabel(wordCount: words, wpm: model.preferences.wpm)
    }

    /// "612 words" / "1 word".
    static func wordsLabel(_ count: Int) -> String {
        return count == 1 ? "1 word" : "\(count) words"
    }

    /// "3 pieces" / "1 piece".
    static func piecesLabel(_ count: Int) -> String {
        return count == 1 ? "1 piece" : "\(count) pieces"
    }

    static func categoryName(for item: CatalogItem, model: AppModel) -> String {
        return model.catalog.category(id: item.categoryId)?.name ?? "Reading"
    }

    /// Saved progress for a bundled piece; nil when none or when it belongs to an older body.
    static func progress(for item: CatalogItem, model: AppModel) -> ReadingProgress? {
        return model.library.progress(for: ContentKey.builtIn(item.id), revision: item.contentVersion)
    }

    /// "01", "02", … for numbered rows.
    static func ordinal(_ number: Int) -> String {
        return number < 10 ? "0\(number)" : "\(number)"
    }
}

// MARK: - Row

/// One bundled piece in a list: optional number, title, "Category · length", and the saved /
/// completed / progress status. The whole row is a link to the piece's detail screen.
struct CatalogRow: View {
    private let item: CatalogItem
    private let number: Int?

    init(item: CatalogItem, number: Int? = nil) {
        self.item = item
        self.number = number
    }

    var body: some View {
        NavigationLink(value: Route.item(item.id)) {
            CatalogRowFace(item: item, number: number)
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityIdentifier("row.\(item.id)")
    }
}

private struct CatalogRowFace: View {
    let item: CatalogItem
    let number: Int?

    @Environment(AppModel.self) private var model
    @Environment(\.tide) private var tide
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(Localization.self) private var loc

    var body: some View {
        VStack(spacing: 0) {
            layout
                .padding(.vertical, TideSpace.m)
                .frame(maxWidth: .infinity, minHeight: 67, alignment: .leading)
            Rectangle()
                .fill(tide.border)
                .frame(height: 1)
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var layout: some View {
        if dynamicTypeSize.isAccessibilitySize {
            // Largest text sizes: the status moves under the title.
            VStack(alignment: .leading, spacing: TideSpace.s) {
                CatalogRowTitles(title: item.title, meta: metaText)
                status
            }
        } else {
            HStack(alignment: .center, spacing: 14) {
                numberView
                CatalogRowTitles(title: item.title, meta: metaText)
                Spacer(minLength: TideSpace.s)
                status
            }
        }
    }

    @ViewBuilder
    private var numberView: some View {
        if let number: Int = number {
            Text(verbatim: CatalogFormat.ordinal(number))
                .tideDisplayFont(15, weight: .regular, italic: true, relativeTo: .subheadline)
                .foregroundStyle(tide.accentText)
                .frame(minWidth: 22, alignment: .leading)
                .accessibilityHidden(true)
        }
    }

    private var status: some View {
        ProgressRowStatus(
            progress: CatalogFormat.progress(for: item, model: model),
            isBookmarked: model.library.isBookmarked(item.id)
        )
    }

    private var metaText: String {
        let category: String = CatalogFormat.categoryName(for: item, model: model)
        let words: Int = model.catalog.wordCount(for: item)
        let time: String = loc.readingTimeLabel(wordCount: words, wpm: model.preferences.wpm)
        return category + " · " + time
    }
}

private struct CatalogRowTitles: View {
    let title: String
    let meta: String

    @Environment(\.tide) private var tide

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: title)
                .font(Font.callout.weight(.semibold))
                .foregroundStyle(tide.primaryText)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: meta)
                .font(TideFont.meta)
                .foregroundStyle(tide.secondaryText)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
