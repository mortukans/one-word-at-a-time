// CategoryScreen.swift — S02. Aqua header with the genre's oversized italic initial and a wave
// edge, then numbered cards for its pieces. Text on the header is always `primaryText`.

import SwiftUI

// MARK: - Sort

enum CategorySort: String, CaseIterable, Identifiable {
    case curated
    case shortest
    case alphabetical

    var id: String {
        return rawValue
    }

    var label: String {
        switch self {
        case .curated:
            return "Curated order"
        case .shortest:
            return "Shortest first"
        case .alphabetical:
            return "Alphabetical"
        }
    }

    func apply(to items: [CatalogItem], catalog: CatalogRepository) -> [CatalogItem] {
        switch self {
        case .curated:
            return items
        case .shortest:
            return DiscoverSort.sortedByLength(items, catalog: catalog)
        case .alphabetical:
            return DiscoverSort.sortedByTitle(items)
        }
    }
}

// MARK: - Screen

struct CategoryScreen: View {
    private let categoryID: String

    @Environment(AppModel.self) private var model
    @Environment(AppRouter.self) private var router
    @Environment(\.tide) private var tide

    @State private var sort: CategorySort = CategorySort.curated

    init(categoryID: String) {
        self.categoryID = categoryID
    }

    var body: some View {
        content
            .background(tide.background.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(Visibility.visible, for: .navigationBar)
            // Solid backdrop in the header's water colour: seamless above the aqua header, and
            // the cards never scroll unbacked behind the status bar or the back button.
            .toolbarBackground(barColor, for: .navigationBar)
            .toolbarBackground(Visibility.visible, for: .navigationBar)
    }

    @ViewBuilder
    private var content: some View {
        if let category: CatalogCategory = model.catalog.category(id: categoryID) {
            CategoryLoadedView(
                category: category,
                items: sort.apply(to: model.catalog.items(in: categoryID), catalog: model.catalog),
                sort: $sort,
                onBack: goBack
            )
        } else {
            CategoryMissingView(onBack: goBack)
        }
    }

    private func goBack() {
        router.pop()
    }

    /// Water above the aqua header; the page colour when there is no header (missing genre).
    private var barColor: Color {
        return model.catalog.category(id: categoryID) != nil ? tide.water : tide.background
    }
}

// MARK: - Loaded

private struct CategoryLoadedView: View {
    let category: CatalogCategory
    let items: [CatalogItem]
    @Binding var sort: CategorySort
    let onBack: () -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                CategoryHeader(category: category, count: items.count)
                list
            }
        }
        .navigationTitle(Text(verbatim: category.name))
        .toolbar {
            // The header shows the name; the title only labels the back button of the next screen.
            ToolbarItem(placement: .principal) {
                Color.clear
                    .frame(width: 1, height: 1)
                    .accessibilityHidden(true)
            }
            ToolbarItem(placement: .topBarTrailing) {
                CategorySortMenu(sort: $sort)
            }
        }
    }

    @ViewBuilder
    private var list: some View {
        if items.isEmpty {
            EmptyStateView(
                lottie: TideLottie.paperBoat.rawValue,
                title: loc("Nothing here yet."),
                message: loc("This genre has no pieces in this version of the app."),
                buttonTitle: loc("Back"),
                action: onBack
            )
            .padding(.top, TideSpace.xl)
            .accessibilityIdentifier("category.empty")
        } else {
            CategoryRows(items: items)
            Text(verbatim: loc.fmt("Minutes shown at your pace: %d WPM.", model.preferences.wpm))
                .font(Font.caption)
                .foregroundStyle(tide.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 28)
                .padding(.top, 14)
                .padding(.bottom, TideSpace.xl)
        }
    }
}

private struct CategoryRows: View {
    let items: [CatalogItem]

    var body: some View {
        VStack(spacing: TideSpace.m) {
            ForEach(Array(items.enumerated()), id: \.element.id) { entry in
                CategoryRow(item: entry.element, number: entry.offset + 1)
            }
        }
        .padding(.horizontal, TideSpace.screenMargin)
        .padding(.top, TideSpace.s)
    }
}

// MARK: - Missing (defensive)

private struct CategoryMissingView: View {
    let onBack: () -> Void

    @Environment(Localization.self) private var loc

    var body: some View {
        ScrollView {
            EmptyStateView(
                lottie: TideLottie.paperBoat.rawValue,
                title: loc("This shelf is missing."),
                message: loc("That genre could not be found in the built-in library."),
                buttonTitle: loc("Back"),
                action: onBack
            )
            .padding(.top, TideSpace.xxl)
        }
        .accessibilityIdentifier("category.missing")
    }
}

// MARK: - Header

private struct CategoryHeader: View {
    let category: CatalogCategory
    let count: Int

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: loc("Genre · ") + "\(count) " + loc.piecesUnit(count))
                .tideEyebrow(color: tide.primaryText)
            TideHeadline(category.name, size: headlineSize)
                .minimumScaleFactor(0.5)
                .padding(.top, 6)
            Text(verbatim: category.blurb)
                .font(Font.subheadline)
                .lineSpacing(TideFont.bodyLineSpacing)
                .foregroundStyle(tide.primaryText)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 280, alignment: .leading)
                .padding(.top, TideSpace.m)
        }
        .padding(.horizontal, TideSpace.screenMargin)
        .padding(.top, TideSpace.m)
        .padding(.bottom, 64)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .topTrailing) {
            CategoryInitial(letter: String(category.name.prefix(1)))
        }
        .clipped()
        .overlay(alignment: .bottom) {
            WaveEdge(height: 34)
        }
        // The water continues upwards behind the navigation bar (and when the list is pulled down).
        .background(tide.water.padding(.top, -800))
    }

    /// Display XL (56) for short names; long single words ("Philosophical", "Microfiction")
    /// drop to 40 so that no word has to break.
    private var headlineSize: CGFloat {
        let words: [Substring] = category.name.split(separator: " ")
        var longest: Int = 0
        for word in words {
            longest = max(longest, word.count)
        }
        return longest >= 10 ? 40 : 56
    }
}

/// The oversized italic initial behind the header text. Decorative.
private struct CategoryInitial: View {
    let letter: String

    @Environment(\.tide) private var tide

    var body: some View {
        Text(verbatim: letter)
            .font(TideFont.display(300, weight: .light, italic: true))
            .foregroundStyle(tide.waterDeep)
            .lineLimit(1)
            .fixedSize()
            .offset(x: 20, y: -70)
            .accessibilityHidden(true)
    }
}

// MARK: - Sort menu

private struct CategorySortMenu: View {
    @Binding var sort: CategorySort

    @Environment(Localization.self) private var loc

    var body: some View {
        Menu {
            Picker(loc("Sort"), selection: $sort) {
                ForEach(CategorySort.allCases) { (option: CategorySort) in
                    Text(verbatim: loc(option.label))
                        .tag(option)
                }
            }
        } label: {
            Text(verbatim: loc("Sort"))
                .font(TideFont.label)
        }
        .accessibilityLabel(Text(verbatim: loc.fmt("Sort. Current order: %@", loc(sort.label))))
        .accessibilityIdentifier("category.sort")
    }
}

// MARK: - Row

/// A numbered card: title, author, minutes at the user's pace, word count and the row state.
private struct CategoryRow: View {
    let item: CatalogItem
    let number: Int

    var body: some View {
        NavigationLink(value: Route.item(item.id)) {
            TideCard(padding: TideSpace.l) {
                CategoryRowBody(item: item, number: number)
            }
            .contentShape(RoundedRectangle(cornerRadius: TideRadius.card, style: .continuous))
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityIdentifier("row.\(item.id)")
    }
}

private struct CategoryRowBody: View {
    let item: CatalogItem
    let number: Int

    @Environment(AppModel.self) private var model
    @Environment(\.tide) private var tide
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(Localization.self) private var loc

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                // Largest text sizes: the status moves under the title.
                VStack(alignment: .leading, spacing: TideSpace.s) {
                    texts
                    status
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(alignment: .center, spacing: TideSpace.l) {
                    numberView
                    texts
                    Spacer(minLength: 0)
                    status
                }
            }
        }
    }

    private var numberView: some View {
        Text(verbatim: CatalogFormat.ordinal(number))
            .font(TideFont.display(40, weight: .light, italic: true))
            .foregroundStyle(tide.accentText)
            .lineLimit(1)
            .fixedSize()
            .frame(minWidth: 48, alignment: .leading)
            .accessibilityHidden(true)
    }

    private var texts: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: item.title)
                .font(Font.body.weight(.semibold))
                .foregroundStyle(tide.primaryText)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: item.author)
                .font(TideFont.meta)
                .foregroundStyle(tide.secondaryText)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: metricsText)
                .font(TideFont.meta)
                .foregroundStyle(tide.secondaryText)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var status: some View {
        ProgressRowStatus(
            progress: CatalogFormat.progress(for: item, model: model),
            isBookmarked: model.library.isBookmarked(item.id)
        )
    }

    private var metricsText: String {
        let words: Int = model.catalog.wordCount(for: item)
        return loc.metrics(wordCount: words, wpm: model.preferences.wpm)
    }
}
