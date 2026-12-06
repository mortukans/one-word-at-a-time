// LibraryScreen.swift — S04 My Library ("My Library" and "Library — empty" boards).
//
// A List (for swipe actions) dressed as cards. Root screen of the Library tab: RootView hosts it
// in a NavigationStack and insets it for the floating tab bar.

import SwiftUI

struct LibraryScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(AppRouter.self) private var router
    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    @State private var filter: LibraryFilter = LibraryFilter.myTexts
    @State private var query: String = ""
    @State private var wordCache: LibraryWordCountCache = LibraryWordCountCache()
    @State private var loadNoticeDismissed: Bool = false

    @State private var renameTarget: UserText? = nil
    @State private var renameDraft: String = ""
    @State private var showRename: Bool = false

    @State private var deleteTarget: UserText? = nil
    @State private var showDelete: Bool = false

    @State private var errorTitle: String = ""
    @State private var errorMessage: String = ""
    @State private var showError: Bool = false
    @State private var reportedError: LibraryError? = nil

    @State private var shareItem: LibraryShareItem? = nil

    /// Breathing room under the last row. RootView already insets the stack for the floating
    /// tab bar, so this is only a margin.
    private static let bottomMargin: CGFloat = 96 // clears the floating tab bar

    /// Swipe-action labels are always white, so their grounds are the three palette colours that
    /// carry white text in every theme (Deep, Slate and the light danger red).
    private static let swipeAccent: Color = TidePalette.light.accentText
    private static let swipeNeutral: Color = TidePalette.light.secondaryText
    private static let swipeDanger: Color = TidePalette.light.danger

    init() {
    }

    var body: some View {
        withErrorHandling
    }

    // MARK: Derived state

    private var isSearching: Bool {
        return !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var currentRows: [LibraryRowModel] {
        if isSearching {
            return LibraryRowBuilder.textRows(model.library.searchTexts(query), model: model, cache: wordCache)
        }
        switch filter {
        case .myTexts:
            return LibraryRowBuilder.textRows(model.library.texts, model: model, cache: wordCache)
        case .saved:
            return LibraryRowBuilder.savedRows(model: model)
        case .inProgress:
            return LibraryRowBuilder.inProgressRows(model: model, cache: wordCache)
        case .history:
            return LibraryRowBuilder.historyRows(model: model, cache: wordCache)
        }
    }

    private var emptyKind: LibraryEmptyKind {
        if isSearching {
            return LibraryEmptyKind.noMatches
        }
        switch filter {
        case .myTexts:
            return LibraryEmptyKind.noTexts
        case .saved:
            return LibraryEmptyKind.noSaved
        case .inProgress:
            return LibraryEmptyKind.noInProgress
        case .history:
            return LibraryEmptyKind.noHistory
        }
    }

    private var showsLoadNotice: Bool {
        return model.library.loadFailed && !loadNoticeDismissed
    }

    private var showsSwipeHint: Bool {
        return !isSearching && filter == LibraryFilter.myTexts
    }

    // MARK: Layers

    private var list: some View {
        List {
            headerRows
            contentRows(currentRows)
            Color.clear
                .frame(height: LibraryScreen.bottomMargin)
                .libraryPlainRow(top: 0, bottom: 0)
                .accessibilityHidden(true)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(tide.background.ignoresSafeArea())
        .scrollDismissesKeyboard(.immediately)
        .searchable(text: $query, prompt: Text(verbatim: loc("Search your texts")))
        // No bar title: the screen's own "Your library" headline is the title.
        .navigationTitle(Text(verbatim: ""))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(Visibility.visible, for: .navigationBar)
    }

    private var withDialogs: some View {
        list
            .alert(
                Text(verbatim: loc("Rename")),
                isPresented: $showRename,
                actions: {
                    TextField(loc("Title"), text: $renameDraft)
                    Button(loc("Cancel"), role: .cancel) {
                        renameTarget = nil
                    }
                    Button(loc("Save")) {
                        commitRename()
                    }
                },
                message: {
                    Text(verbatim: loc("Renaming keeps your place in the text."))
                }
            )
            .confirmationDialog(
                Text(verbatim: deleteDialogTitle),
                isPresented: $showDelete,
                titleVisibility: .visible,
                actions: {
                    Button(loc("Delete"), role: .destructive) {
                        confirmDelete()
                    }
                    Button(loc("Cancel"), role: .cancel) {
                        deleteTarget = nil
                    }
                },
                message: {
                    Text(verbatim: loc("This removes the text and its reading progress from this iPhone."))
                }
            )
            .sheet(item: $shareItem) { (item: LibraryShareItem) in
                LibraryShareSheet(text: item.text)
                    .presentationDetents([.medium, .large])
            }
    }

    private var withErrorHandling: some View {
        withDialogs
            .alert(
                Text(verbatim: errorTitle),
                isPresented: $showError,
                actions: {
                    Button(loc("OK")) {
                    }
                },
                message: {
                    Text(verbatim: errorMessage)
                }
            )
            .onChange(of: model.library.lastError) { (_: LibraryError?, newValue: LibraryError?) in
                storeErrorChanged(newValue)
            }
            .onAppear {
                storeErrorChanged(model.library.lastError)
            }
    }

    // MARK: Rows

    @ViewBuilder
    private var headerRows: some View {
        LibraryHeaderView(onAdd: addText)
            .libraryPlainRow(top: TideSpace.s, bottom: TideSpace.s)
        if showsLoadNotice {
            LibraryLoadNotice(onDismiss: { loadNoticeDismissed = true })
                .libraryPlainRow()
        }
        if isSearching {
            Text(verbatim: loc("In your texts"))
                .tideEyebrow()
                .libraryPlainRow(top: TideSpace.s, bottom: 2)
        } else {
            filterPicker
                .libraryPlainRow(top: TideSpace.s, bottom: TideSpace.s)
        }
    }

    private var filterPicker: some View {
        Picker(loc("Filter"), selection: $filter) {
            ForEach(LibraryFilter.allCases) { (option: LibraryFilter) in
                Text(verbatim: loc(option.label)).tag(option)
            }
        }
        .pickerStyle(.segmented)
        .accessibilityLabel(Text(verbatim: loc("Filter")))
        .accessibilityIdentifier("library.filter")
    }

    @ViewBuilder
    private func contentRows(_ rows: [LibraryRowModel]) -> some View {
        if rows.isEmpty {
            // Edge to edge: the water band of the empty state runs off both sides of the screen.
            LibraryEmptyView(kind: emptyKind, onAdd: addText)
                .libraryPlainRow(top: 6, bottom: 6, horizontal: 0)
        } else {
            ForEach(rows) { (row: LibraryRowModel) in
                rowView(row)
            }
            if showsSwipeHint {
                Text(verbatim: loc("Swipe a text for Rename, Edit and Delete. Everything here stays on this iPhone."))
                    .font(Font.caption)
                    .foregroundStyle(tide.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .libraryPlainRow(top: TideSpace.s, bottom: TideSpace.s)
            }
        }
    }

    @ViewBuilder
    private func rowView(_ row: LibraryRowModel) -> some View {
        switch row.kind {
        case .userText(let text):
            userRow(row, text: text)
        case .catalogItem(let item):
            catalogRow(row, item: item)
        }
    }

    // MARK: Personal text row

    private func userRow(_ row: LibraryRowModel, text: UserText) -> some View {
        Button {
            open(text)
        } label: {
            LibraryCardView(row: row)
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityLabel(Text(verbatim: row.spokenLabel))
        .accessibilityHint(Text(verbatim: loc("Opens the reader")))
        .accessibilityIdentifier("library.text." + text.title)
        .libraryPlainRow()
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            userTrailingActions(text)
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            userLeadingActions(text)
        }
        .contextMenu {
            userMenu(text)
        }
    }

    @ViewBuilder
    private func userTrailingActions(_ text: UserText) -> some View {
        Button {
            askDelete(text)
        } label: {
            Label(loc("Delete"), systemImage: "trash")
        }
        .tint(LibraryScreen.swipeDanger)
        Button {
            edit(text)
        } label: {
            Label(loc("Edit"), systemImage: "pencil")
        }
        .tint(LibraryScreen.swipeAccent)
        Button {
            beginRename(text)
        } label: {
            Label(loc("Rename"), systemImage: "character.cursor.ibeam")
        }
        .tint(LibraryScreen.swipeNeutral)
    }

    @ViewBuilder
    private func userLeadingActions(_ text: UserText) -> some View {
        Button {
            open(text)
        } label: {
            Label(loc("Open"), systemImage: "play.fill")
        }
        .tint(LibraryScreen.swipeAccent)
        Button {
            shareItem = LibraryShareItem(text: text.body)
        } label: {
            Label(loc("Share"), systemImage: "square.and.arrow.up")
        }
        .tint(LibraryScreen.swipeNeutral)
    }

    @ViewBuilder
    private func userMenu(_ text: UserText) -> some View {
        Button {
            open(text)
        } label: {
            Label(loc("Open"), systemImage: "play")
        }
        Button {
            beginRename(text)
        } label: {
            Label(loc("Rename"), systemImage: "character.cursor.ibeam")
        }
        Button {
            edit(text)
        } label: {
            Label(loc("Edit"), systemImage: "pencil")
        }
        ShareLink(item: text.body) {
            Label(loc("Share"), systemImage: "square.and.arrow.up")
        }
        Divider()
        Button(role: .destructive) {
            askDelete(text)
        } label: {
            Label(loc("Delete"), systemImage: "trash")
        }
    }

    // MARK: Bundled piece row

    private func catalogRow(_ row: LibraryRowModel, item: CatalogItem) -> some View {
        Button {
            openItem(item)
        } label: {
            LibraryCardView(row: row)
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityLabel(Text(verbatim: row.spokenLabel))
        .accessibilityHint(Text(verbatim: loc("Opens the piece")))
        .accessibilityIdentifier("library.item." + item.id)
        .libraryPlainRow()
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            catalogTrailingActions(item)
        }
        .contextMenu {
            catalogMenu(item)
        }
    }

    @ViewBuilder
    private func catalogTrailingActions(_ item: CatalogItem) -> some View {
        if model.library.isBookmarked(item.id) {
            Button {
                removeFromSaved(item)
            } label: {
                Label(loc("Remove from saved"), systemImage: "bookmark.slash")
            }
            .tint(LibraryScreen.swipeNeutral)
        }
    }

    @ViewBuilder
    private func catalogMenu(_ item: CatalogItem) -> some View {
        Button {
            openItem(item)
        } label: {
            Label(loc("Open"), systemImage: "book")
        }
        if model.library.isBookmarked(item.id) {
            Button {
                removeFromSaved(item)
            } label: {
                Label(loc("Remove from saved"), systemImage: "bookmark.slash")
            }
        }
    }

    // MARK: Actions

    private func addText() {
        router.push(Route.editor(nil))
    }

    private func edit(_ text: UserText) {
        router.push(Route.editor(text.id))
    }

    private func open(_ text: UserText) {
        let current: UserText = model.library.text(id: text.id) ?? text
        router.openReader(model.library.readable(current), model: model)
    }

    private func openItem(_ item: CatalogItem) {
        router.push(Route.item(item.id))
    }

    private func removeFromSaved(_ item: CatalogItem) {
        if model.library.isBookmarked(item.id) {
            model.library.toggleBookmark(item.id)
        }
    }

    private func beginRename(_ text: UserText) {
        renameTarget = text
        renameDraft = text.title
        showRename = true
    }

    /// Rename only: the body is passed back unchanged, so the store keeps the reading progress.
    private func commitRename() {
        guard let target: UserText = renameTarget else {
            return
        }
        renameTarget = nil
        let newTitle: String = TextValidation.normalizedTitle(renameDraft)
        if newTitle.isEmpty {
            return
        }
        if TextValidation.characterCount(newTitle) > ReaderLimits.maxTitleCharacters {
            presentError(title: loc("That title is too long."), message: loc("Titles can be up to 100 characters."))
            return
        }
        guard let current: UserText = model.library.text(id: target.id) else {
            return
        }
        do {
            try model.library.updateText(id: current.id, title: newTitle, body: current.body)
        } catch {
            presentSaveError()
        }
    }

    private func askDelete(_ text: UserText) {
        deleteTarget = text
        showDelete = true
    }

    private var deleteDialogTitle: String {
        let title: String = deleteTarget?.title ?? loc("this text")
        return loc.fmt("Delete “%@”?", title)
    }

    private func confirmDelete() {
        guard let target: UserText = deleteTarget else {
            return
        }
        deleteTarget = nil
        do {
            try model.library.deleteText(id: target.id)
        } catch {
            presentSaveError()
        }
    }

    // MARK: Errors

    private func presentSaveError() {
        reportedError = model.library.lastError
        presentError(title: loc("Couldn't save."), message: loc("Your iPhone may be low on storage."))
    }

    /// Failures of the store's non-throwing operations (bookmarks, last-opened dates) only show
    /// up in `lastError`; report each one once.
    private func storeErrorChanged(_ newValue: LibraryError?) {
        guard let failure: LibraryError = newValue else {
            reportedError = nil
            return
        }
        if reportedError == failure {
            return
        }
        reportedError = failure
        presentError(title: loc("Couldn't save."), message: loc("Your iPhone may be low on storage."))
    }

    /// Waits a moment so an alert or dialog that is still closing does not swallow this one.
    private func presentError(title: String, message: String) {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 450_000_000)
            errorTitle = title
            errorMessage = message
            showError = true
        }
    }
}
