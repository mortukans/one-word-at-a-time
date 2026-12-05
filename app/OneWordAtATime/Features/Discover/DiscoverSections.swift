// DiscoverSections.swift — the sections of the Discover screen, each a small view.

import SwiftUI

// MARK: - Header

/// Eyebrow, search button and the headline. `onSearch == nil` hides the search button.
struct DiscoverHeader: View {
    private let onSearch: (() -> Void)?

    @Environment(Localization.self) private var loc

    init(onSearch: (() -> Void)?) {
        self.onSearch = onSearch
    }

    var body: some View {
        VStack(alignment: .leading, spacing: TideSpace.s) {
            HStack(alignment: .center, spacing: TideSpace.m) {
                Text(verbatim: loc("One Word at a Time"))
                    .tideEyebrow()
                Spacer(minLength: 0)
                searchButton
            }
            .frame(minHeight: TideLayout.touchMin)
            TideHeadline(loc("What will you read today?"))
        }
        .padding(.horizontal, TideSpace.screenMargin)
        .padding(.top, TideSpace.s)
    }

    @ViewBuilder
    private var searchButton: some View {
        if let onSearch = onSearch {
            TideRoundIconButton(systemName: "magnifyingglass", label: loc("Search"), action: onSearch)
                .accessibilityIdentifier("discover.search")
        }
    }
}

// MARK: - Search bar

/// The search field, pinned under the navigation bar while searching. Takes focus when it appears.
struct DiscoverSearchBar: View {
    @Binding private var query: String
    private let onCancel: () -> Void

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc
    @FocusState private var isFocused: Bool

    init(query: Binding<String>, onCancel: @escaping () -> Void) {
        self._query = query
        self.onCancel = onCancel
    }

    var body: some View {
        HStack(alignment: .center, spacing: TideSpace.m) {
            field
            Button(action: onCancel) {
                Text(verbatim: loc("Cancel"))
            }
            .buttonStyle(TideTextButtonStyle())
            .accessibilityLabel(Text(verbatim: loc("Cancel search")))
            .accessibilityIdentifier("discover.search.cancel")
        }
        .padding(.horizontal, TideSpace.screenMargin)
        .padding(.vertical, TideSpace.s)
        .background(tide.background)
        .task {
            await focusField()
        }
    }

    private var field: some View {
        HStack(alignment: .center, spacing: TideSpace.s) {
            Image(systemName: "magnifyingglass")
                .font(Font.subheadline.weight(.semibold))
                .foregroundStyle(tide.secondaryText)
                .accessibilityHidden(true)
            TextField(loc("Search titles, authors and words"), text: $query)
                .font(TideFont.body)
                .foregroundStyle(tide.primaryText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .submitLabel(.search)
                .focused($isFocused)
                .accessibilityLabel(Text(verbatim: loc("Search")))
                .accessibilityIdentifier("discover.search.field")
            clearButton
        }
        .padding(.horizontal, TideSpace.m)
        .frame(minHeight: TideLayout.touchMin)
        .background(Capsule().fill(tide.surfaceElevated))
    }

    @ViewBuilder
    private var clearButton: some View {
        if !query.isEmpty {
            Button(action: { query = "" }) {
                Image(systemName: "xmark.circle.fill")
                    .font(Font.body)
                    .foregroundStyle(tide.secondaryText)
                    .frame(width: 32, height: TideLayout.touchMin)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityLabel(Text(verbatim: loc("Clear search")))
        }
    }

    @MainActor
    private func focusField() async {
        do {
            // Give the field a moment to enter the hierarchy before asking for the keyboard.
            try await Task.sleep(nanoseconds: 150_000_000)
        } catch {
            return
        }
        isFocused = true
    }
}

// MARK: - Catalog unavailable (S09)

struct DiscoverCatalogUnavailable: View {
    private let onOpenLibrary: () -> Void

    @Environment(Localization.self) private var loc

    init(onOpenLibrary: @escaping () -> Void) {
        self.onOpenLibrary = onOpenLibrary
    }

    var body: some View {
        EmptyStateView(
            lottie: TideLottie.paperBoat.rawValue,
            title: loc("The shelves are empty."),
            message: loc("The built-in library could not be loaded. Your own texts are still in My Library."),
            buttonTitle: loc("Open My Library"),
            action: onOpenLibrary
        )
        .padding(.top, TideSpace.xxl)
        .accessibilityIdentifier("discover.unavailable")
    }
}

// MARK: - Search results

struct DiscoverSearchResults: View {
    private let results: [CatalogItem]
    private let isPending: Bool

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    init(results: [CatalogItem], isPending: Bool) {
        self.results = results
        self.isPending = isPending
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if isPending && results.isEmpty {
                pending
            } else if results.isEmpty {
                EmptyStateView(
                    lottie: TideLottie.paperBoat.rawValue,
                    title: loc("No matches yet."),
                    message: loc("Try another word.")
                )
                .padding(.top, TideSpace.xl)
                .accessibilityIdentifier("discover.search.empty")
            } else {
                resultList
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var pending: some View {
        Text(verbatim: loc("Searching…"))
            .font(TideFont.meta)
            .foregroundStyle(tide.secondaryText)
            .padding(.horizontal, TideSpace.screenMargin)
            .padding(.top, TideSpace.xl)
    }

    private var resultList: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader(loc("Results"), trailing: countText)
                .padding(.top, TideSpace.l)
                .padding(.bottom, TideSpace.xs)
            ForEach(results) { (item: CatalogItem) in
                CatalogRow(item: item)
            }
        }
        .padding(.horizontal, TideSpace.screenMargin)
    }

    private var countText: String {
        return results.count == 1 ? loc("1 match") : loc.fmt("%d matches", results.count)
    }
}

// MARK: - Continue reading

/// The quiet card shown only when something is in progress.
struct DiscoverContinueCard: View {
    private let title: String
    private let fraction: Double
    private let action: () -> Void

    @Environment(Localization.self) private var loc

    init(title: String, fraction: Double, action: @escaping () -> Void) {
        self.title = title
        self.fraction = fraction
        self.action = action
    }

    private var percent: Int {
        return ProgressRowStatus.percent(for: fraction)
    }

    var body: some View {
        Button(action: action) {
            DiscoverContinueFace(title: title, fraction: fraction, percent: percent)
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityLabel(Text(verbatim: loc.fmt("Continue reading %@, %d percent read", title, percent)))
        .accessibilityIdentifier("discover.continue")
    }
}

private struct DiscoverContinueFace: View {
    let title: String
    let fraction: Double
    let percent: Int

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            DiscoverTideDial(fraction: fraction, percent: percent)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: loc("Continue reading"))
                    .font(Font.caption.weight(.semibold))
                    .foregroundStyle(tide.accentText)
                Text(verbatim: title)
                    .font(Font.callout.weight(.semibold))
                    .foregroundStyle(tide.primaryText)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: TideSpace.s)
            playGlyph
        }
        .padding(.leading, TideSpace.m)
        .padding(.trailing, 14)
        .padding(.vertical, TideSpace.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(tide.surface)
        )
        .tideCardShadow()
        .contentShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private var playGlyph: some View {
        Image(systemName: "play.fill")
            .font(Font.system(size: 15, weight: .semibold))
            .foregroundStyle(tide.onAction)
            .frame(width: 44, height: 44)
            .background(Circle().fill(tide.actionFill))
            .accessibilityHidden(true)
    }
}

/// A small round "tide": water up to the fraction read, with the percentage on top.
private struct DiscoverTideDial: View {
    let fraction: Double
    let percent: Int

    @Environment(\.tide) private var tide

    static let side: CGFloat = 52

    private var clamped: CGFloat {
        let safe: Double = fraction.isNaN ? 0 : fraction
        return CGFloat(min(max(safe, 0), 1))
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Rectangle()
                .fill(tide.surfaceElevated)
            Rectangle()
                .fill(tide.water)
                .frame(height: DiscoverTideDial.side * clamped)
        }
        .frame(width: DiscoverTideDial.side, height: DiscoverTideDial.side)
        .clipShape(Circle())
        .overlay {
            Text(verbatim: "\(percent)%")
                .font(Font.system(size: 13, weight: .bold))
                .foregroundStyle(tide.primaryText)
                .monospacedDigit()
        }
        .accessibilityHidden(true)
    }
}

// MARK: - A little something

/// A horizontal row of a few short pieces, rotating once a day.
struct DiscoverLittleSomething: View {
    private let items: [CatalogItem]

    @Environment(Localization.self) private var loc

    init(items: [CatalogItem]) {
        self.items = items
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionHeader(loc("A little something"))
                .padding(.horizontal, TideSpace.screenMargin)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: TideSpace.m) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { entry in
                        DiscoverLittleTile(item: entry.element, variant: entry.offset % 3)
                    }
                }
                .padding(.horizontal, TideSpace.screenMargin)
                .padding(.vertical, 6)
            }
        }
    }
}

private struct DiscoverLittleTile: View {
    let item: CatalogItem
    let variant: Int

    var body: some View {
        NavigationLink(value: Route.item(item.id)) {
            DiscoverLittleTileFace(item: item, variant: variant)
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityIdentifier("little.\(item.id)")
    }
}

private struct DiscoverLittleTileFace: View {
    let item: CatalogItem
    let variant: Int

    @Environment(AppModel.self) private var model
    @Environment(\.tide) private var tide

    static let side: CGFloat = 150

    var body: some View {
        VStack(alignment: .leading, spacing: TideSpace.m) {
            Text(verbatim: metaText)
                .font(Font.caption.weight(.semibold))
                .foregroundStyle(metaColor)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Text(verbatim: item.title)
                .tideDisplayFont(24, weight: .regular, italic: false, relativeTo: .title2)
                .foregroundStyle(titleColor)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(TideSpace.l)
        .frame(width: DiscoverLittleTileFace.side, alignment: .leading)
        .frame(minHeight: DiscoverLittleTileFace.side, alignment: .topLeading)
        .background(ground)
        .contentShape(RoundedRectangle(cornerRadius: TideRadius.card, style: .continuous))
    }

    private var metaText: String {
        let category: String = CatalogFormat.categoryName(for: item, model: model)
        let time: String = CatalogFormat.readingTime(for: item, model: model)
        return category + " · " + time
    }

    /// 0 = ink tile, 1 = white card, 2 = tint tile.
    private var kind: Int {
        return ((variant % 3) + 3) % 3
    }

    private var fill: Color {
        switch kind {
        case 0:
            return tide.actionFill
        case 1:
            return tide.surface
        default:
            return tide.tint
        }
    }

    private var titleColor: Color {
        return kind == 0 ? tide.onAction : tide.primaryText
    }

    /// Small text: accent only on the white card; ink on the tint tile, `onAction` on the ink tile.
    private var metaColor: Color {
        switch kind {
        case 0:
            return tide.onAction
        case 1:
            return tide.accentText
        default:
            return tide.primaryText
        }
    }

    @ViewBuilder
    private var ground: some View {
        if kind == 1 {
            RoundedRectangle(cornerRadius: TideRadius.card, style: .continuous)
                .fill(fill)
                .tideCardShadow()
        } else {
            RoundedRectangle(cornerRadius: TideRadius.card, style: .continuous)
                .fill(fill)
        }
    }
}

// MARK: - Explore by genre

struct DiscoverGenres: View {
    private let categories: [CatalogCategory]
    private let onOpen: (String) -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(Localization.self) private var loc

    init(categories: [CatalogCategory], onOpen: @escaping (String) -> Void) {
        self.categories = categories
        self.onOpen = onOpen
    }

    private var columns: [GridItem] {
        let column: GridItem = GridItem(.flexible(minimum: 0), spacing: 10, alignment: .top)
        if dynamicTypeSize.isAccessibilitySize {
            return [column]
        }
        return [column, column]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: TideSpace.m) {
            SectionHeader(loc("Explore by genre"))
            LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                ForEach(Array(categories.enumerated()), id: \.element.id) { entry in
                    tile(for: entry.element, index: entry.offset)
                }
            }
        }
        .padding(.horizontal, TideSpace.screenMargin)
    }

    private func tile(for category: CatalogCategory, index: Int) -> some View {
        let categoryID: String = category.id
        let open: (String) -> Void = onOpen
        return GenreTile(
            name: category.name,
            count: model.catalog.items(in: categoryID).count,
            initial: String(category.name.prefix(1)),
            tintIndex: index,
            action: { open(categoryID) }
        )
        .accessibilityIdentifier("genre.\(categoryID)")
    }
}

// MARK: - All reads

struct DiscoverAllReads: View {
    private let items: [CatalogItem]
    @Binding private var sort: DiscoverSort
    @Binding private var showsAll: Bool

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    static let collapsedCount: Int = 6

    init(items: [CatalogItem], sort: Binding<DiscoverSort>, showsAll: Binding<Bool>) {
        self.items = items
        self._sort = sort
        self._showsAll = showsAll
    }

    private var visibleItems: [CatalogItem] {
        if showsAll || items.count <= DiscoverAllReads.collapsedCount {
            return items
        }
        return Array(items.prefix(DiscoverAllReads.collapsedCount))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            ForEach(Array(visibleItems.enumerated()), id: \.element.id) { entry in
                CatalogRow(item: entry.element, number: entry.offset + 1)
            }
            toggle
        }
        .padding(.horizontal, TideSpace.screenMargin)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: TideSpace.m) {
            Text(verbatim: loc("All reads"))
                .font(TideFont.section)
                .foregroundStyle(tide.primaryText)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: TideSpace.s)
            DiscoverSortMenu(sort: $sort)
        }
        .padding(.bottom, TideSpace.xs)
    }

    @ViewBuilder
    private var toggle: some View {
        if items.count > DiscoverAllReads.collapsedCount {
            Button(action: { showsAll.toggle() }) {
                Text(verbatim: showsAll ? loc("Show fewer") : loc.fmt("Show all %d", items.count))
            }
            .buttonStyle(TideTextButtonStyle(underlined: true))
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.top, TideSpace.m)
            .accessibilityIdentifier("discover.showAll")
        }
    }
}

/// Featured / Shortest first / Alphabetical.
private struct DiscoverSortMenu: View {
    @Binding var sort: DiscoverSort

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    var body: some View {
        Menu {
            Picker(loc("Sort"), selection: $sort) {
                ForEach(DiscoverSort.allCases) { (option: DiscoverSort) in
                    Text(verbatim: loc(option.label))
                        .tag(option)
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(verbatim: loc(sort.label))
                Image(systemName: "chevron.down")
                    .font(Font.caption2.weight(.bold))
                    .accessibilityHidden(true)
            }
            .font(TideFont.label)
            .foregroundStyle(tide.accentText)
            .frame(minHeight: TideLayout.touchMin)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(Text(verbatim: loc.fmt("Sort all reads. Current order: %@", loc(sort.label))))
        .accessibilityIdentifier("discover.sort")
    }
}
