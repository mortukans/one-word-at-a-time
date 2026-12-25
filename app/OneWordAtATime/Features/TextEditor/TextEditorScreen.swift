// TextEditorScreen.swift — S05 Add / edit text ("Add text" board).
//
// The screen never interprets the user's words (no Markdown, no HTML) and never truncates them:
// text over the limit stays in the editor and only saving is blocked.
// Decision logic lives in TextEditorModel; this file is layout and wiring.

import SwiftUI
import UIKit
import UniformTypeIdentifiers

// MARK: - Screen

struct TextEditorScreen: View {
    private let textID: UUID?

    @Environment(AppModel.self) private var model
    @Environment(AppRouter.self) private var router
    @Environment(\.tide) private var tide

    init(textID: UUID?) {
        self.textID = textID
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(tide.background.ignoresSafeArea())
            .navigationBarBackButtonHidden(true)
            .toolbar(.hidden, for: .navigationBar)
    }

    @ViewBuilder
    private var content: some View {
        if let wantedID: UUID = textID {
            if let text: UserText = model.library.text(id: wantedID) {
                TextEditorForm(existing: text)
            } else {
                TextEditorMissingView(onBack: goBack)
            }
        } else {
            TextEditorForm(existing: nil)
        }
    }

    private func goBack() {
        router.pop()
    }
}

// MARK: - Missing text

private struct TextEditorMissingView: View {
    let onBack: () -> Void

    @Environment(Localization.self) private var loc

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: TideSpace.xl)
            EmptyStateView(
                lottie: nil,
                title: loc("This text is gone."),
                message: loc("It may have been deleted. Your other texts are safe in your library."),
                buttonTitle: loc("Back"),
                action: onBack
            )
            Spacer(minLength: TideSpace.xl)
        }
    }
}

// MARK: - Notices (alerts)

/// One alert at a time: import problems, an empty clipboard, a failed save, or the
/// "your place was reset" notice that is shown before leaving.
struct TextEditorNotice: Equatable {
    enum After: Equatable {
        case stay
        case leave
        case leaveAndRead(UUID)
    }

    let title: String
    let message: String
    let after: After

    static func importFailure(_ error: TextImportError) -> TextEditorNotice {
        switch error {
        case .unreadable:
            return TextEditorNotice(
                title: "Couldn't open that file.",
                message: "The file couldn't be read. Move it to On My iPhone and try again, or paste the words instead.",
                after: .stay
            )
        case .notUTF8:
            return TextEditorNotice(
                title: "This file isn't plain UTF-8 text.",
                message: "Save it as plain text (UTF-8) and try again, or paste the words instead.",
                after: .stay
            )
        case .binary:
            return TextEditorNotice(
                title: "That isn't a text file.",
                message: "Only plain .txt files can be imported.",
                after: .stay
            )
        case .empty:
            return TextEditorNotice(
                title: "That file is empty.",
                message: "There are no words in it to import.",
                after: .stay
            )
        }
    }

    static let emptyClipboard: TextEditorNotice = TextEditorNotice(
        title: "Nothing to paste.",
        message: "Copy some text first, then tap Paste.",
        after: .stay
    )

    static let saveFailed: TextEditorNotice = TextEditorNotice(
        title: "Couldn't save.",
        message: "Your iPhone may be low on storage. Your words are still here in the editor.",
        after: .stay
    )

    static func progressReset(after: After) -> TextEditorNotice {
        return TextEditorNotice(
            title: "Saved.",
            message: "Your place was reset because the text changed.",
            after: after
        )
    }
}

enum TextEditorField: Hashable {
    case title
    case body
}

// MARK: - Form

private struct TextEditorForm: View {
    private let existingID: UUID?

    @Environment(AppModel.self) private var model
    @Environment(AppRouter.self) private var router
    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    @State private var editor: TextEditorModel
    @State private var notice: TextEditorNotice? = nil
    @State private var showNotice: Bool = false
    @State private var showLeaveDialog: Bool = false
    @State private var showImporter: Bool = false
    @State private var pendingImport: ImportedText? = nil
    @State private var showReplaceDialog: Bool = false
    @FocusState private var focus: TextEditorField?

    init(existing: UserText?) {
        self.existingID = existing?.id
        if let existing: UserText = existing {
            self._editor = State(initialValue: TextEditorModel(text: existing))
        } else {
            self._editor = State(initialValue: TextEditorModel())
        }
    }

    var body: some View {
        withDialogs
    }

    // MARK: Layers

    /// True while a field has the keyboard.
    private var isTyping: Bool {
        return focus != nil
    }

    /// The form is at least as tall as the space between the status bar and the bottom bar, so
    /// the text box (the only flexible piece) takes whatever height is left — also while the
    /// keyboard is up. When even its minimum does not fit (small phone, large type) it scrolls.
    ///
    /// "Done" lives in the bottom bar, not in a keyboard toolbar: the system draws keyboard
    /// toolbar items as a floating button over this screen's Save buttons.
    private var scrollLayer: some View {
        GeometryReader { (proxy: GeometryProxy) in
            ScrollView {
                formFields
                    .padding(.horizontal, TideSpace.screenMargin)
                    .padding(.top, TideSpace.s)
                    .padding(.bottom, TideSpace.s)
                    .frame(minHeight: proxy.size.height, alignment: .top)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            TextEditorBottomBar(
                editor: editor,
                showsDone: isTyping,
                onDone: { focus = nil },
                onSave: { save(thenRead: false) },
                onSaveAndRead: { save(thenRead: true) }
            )
        }
    }

    private var withImporter: some View {
        scrollLayer
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [UTType.plainText, UTType.text],
                allowsMultipleSelection: false,
                onCompletion: { (result: Result<[URL], Error>) -> Void in
                    handleImport(result)
                }
            )
    }

    private var withDialogs: some View {
        withImporter
            .alert(
                Text(verbatim: loc(notice?.title ?? "")),
                isPresented: $showNotice,
                actions: {
                    Button(loc("OK")) {
                        noticeDismissed()
                    }
                },
                message: {
                    Text(verbatim: loc(notice?.message ?? ""))
                }
            )
            .confirmationDialog(
                Text(verbatim: loc("You have unsaved changes.")),
                isPresented: $showLeaveDialog,
                titleVisibility: .visible,
                actions: {
                    leaveDialogActions
                },
                message: {
                    Text(verbatim: leaveDialogMessage)
                }
            )
            .confirmationDialog(
                Text(verbatim: loc("Replace the text in the editor?")),
                isPresented: $showReplaceDialog,
                titleVisibility: .visible,
                actions: {
                    Button(loc("Replace with the file"), role: .destructive) {
                        confirmReplace()
                    }
                    Button(loc("Keep my text"), role: .cancel) {
                        pendingImport = nil
                    }
                },
                message: {
                    Text(verbatim: loc("Importing replaces what you have typed here."))
                }
            )
    }

    @ViewBuilder
    private var leaveDialogActions: some View {
        if editor.canSave {
            Button(loc("Save")) {
                save(thenRead: false)
            }
        }
        Button(loc("Discard"), role: .destructive) {
            router.pop()
        }
        Button(loc("Keep editing"), role: .cancel) {
        }
    }

    private var leaveDialogMessage: String {
        if editor.canSave {
            return loc("Save them before you go, or discard them.")
        }
        let reason: String = editor.helper.map { loc.editorHelper($0) } ?? loc("This text can't be saved yet.")
        return loc.fmt("%@ You can keep editing or discard the changes.", reason)
    }

    // MARK: Fields

    private var formFields: some View {
        VStack(alignment: .leading, spacing: 0) {
            TextEditorTopBar(
                onBack: attemptLeave,
                onPaste: pasteFromClipboard,
                onImport: { showImporter = true }
            )
            if !isTyping {
                // Hidden while typing so the text box keeps its height above the keyboard.
                TideHeadline(existingID == nil ? loc("Add your words") : loc("Edit your words"), size: 36)
                    .padding(.top, 14)
            }
            TextEditorTitleField(
                title: $editor.title,
                countLabel: editor.titleCountLabel,
                isOverLimit: editor.titleOverLimitBy > 0,
                focus: $focus
            )
            .padding(.top, 18)
            TextEditorBodyField(text: $editor.body, focus: $focus)
                .padding(.top, TideSpace.l)
        }
    }

    // MARK: Actions

    private func attemptLeave() {
        focus = nil
        if editor.hasUnsavedChanges {
            showLeaveDialog = true
        } else {
            router.pop()
        }
    }

    /// The pasteboard is read only here, on the user's tap.
    private func pasteFromClipboard() {
        let pasted: String = UIPasteboard.general.string ?? ""
        if pasted.isEmpty {
            present(TextEditorNotice.emptyClipboard)
            return
        }
        editor.applyPaste(pasted)
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url: URL = urls.first else {
                return
            }
            do {
                let imported: ImportedText = try TextImporter.importFile(at: url)
                if editor.hasBodyText {
                    pendingImport = imported
                    presentAfterPicker(notice: nil)
                } else {
                    editor.applyImport(imported)
                }
            } catch let importError as TextImportError {
                presentAfterPicker(notice: TextEditorNotice.importFailure(importError))
            } catch {
                presentAfterPicker(notice: TextEditorNotice.importFailure(TextImportError.unreadable))
            }
        case .failure:
            presentAfterPicker(notice: TextEditorNotice.importFailure(TextImportError.unreadable))
        }
    }

    /// The file picker is still animating away when its completion runs; wait a moment so the
    /// alert (or, with `notice == nil`, the replace dialog) is not dropped.
    private func presentAfterPicker(notice pending: TextEditorNotice?) {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 400_000_000)
            if let pending: TextEditorNotice = pending {
                present(pending)
            } else if pendingImport != nil {
                showReplaceDialog = true
            }
        }
    }

    private func confirmReplace() {
        if let imported: ImportedText = pendingImport {
            editor.applyImport(imported)
        }
        pendingImport = nil
    }

    private func present(_ newNotice: TextEditorNotice) {
        notice = newNotice
        showNotice = true
    }

    private func noticeDismissed() {
        let after: TextEditorNotice.After = notice?.after ?? TextEditorNotice.After.stay
        notice = nil
        switch after {
        case .stay:
            break
        case .leave:
            leave(readID: nil)
        case .leaveAndRead(let id):
            leave(readID: id)
        }
    }

    private func save(thenRead: Bool) {
        guard editor.canSave else {
            return
        }
        focus = nil
        let title: String = TextValidation.normalizedTitle(editor.title).isEmpty ? loc("Untitled text") : editor.title
        do {
            if let id: UUID = existingID {
                let progressReset: Bool = try model.library.updateText(id: id, title: title, body: editor.body)
                editor.markSaved()
                if progressReset {
                    let after: TextEditorNotice.After = thenRead ? TextEditorNotice.After.leaveAndRead(id) : TextEditorNotice.After.leave
                    present(TextEditorNotice.progressReset(after: after))
                } else {
                    leave(readID: thenRead ? id : nil)
                }
            } else {
                let saved: UserText = try model.library.addText(
                    title: title,
                    body: editor.body,
                    sourceFileName: editor.sourceFileName
                )
                editor.markSaved()
                leave(readID: thenRead ? saved.id : nil)
            }
        } catch {
            present(TextEditorNotice.saveFailed)
        }
    }

    /// Pops the editor; with `readID` the reader then opens on the saved text.
    private func leave(readID: UUID?) {
        router.pop()
        guard let readID: UUID = readID else {
            return
        }
        guard let text: UserText = model.library.text(id: readID) else {
            return
        }
        router.openReader(model.library.readable(text), model: model)
    }
}

// MARK: - Top bar

private struct TextEditorTopBar: View {
    let onBack: () -> Void
    let onPaste: () -> Void
    let onImport: () -> Void

    @Environment(Localization.self) private var loc

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: TideSpace.s) {
                backButton
                Spacer(minLength: TideSpace.s)
                pasteButton
                importButton
            }
            VStack(alignment: .leading, spacing: TideSpace.s) {
                backButton
                pasteButton
                importButton
            }
        }
    }

    private var backButton: some View {
        Button(action: onBack) {
            TextEditorCancelLabel()
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityLabel(Text(verbatim: loc("Cancel")))
        .accessibilityHint(Text(verbatim: loc("Goes back to your library")))
        .accessibilityIdentifier("editor.back")
    }

    private var pasteButton: some View {
        Button(action: onPaste) {
            TextEditorPillLabel(text: loc("Paste"))
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityLabel(Text(verbatim: loc("Paste")))
        .accessibilityHint(Text(verbatim: loc("Adds the text you copied")))
        .accessibilityIdentifier("editor.paste")
    }

    private var importButton: some View {
        Button(action: onImport) {
            TextEditorPillLabel(text: loc("Import .txt"))
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityLabel(Text(verbatim: loc("Import a text file")))
        .accessibilityHint(Text(verbatim: loc("Opens Files to choose a plain text file")))
        .accessibilityIdentifier("editor.import")
    }
}

private struct TextEditorCancelLabel: View {
    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    var body: some View {
        Text(verbatim: loc("Cancel"))
            .font(Font.callout.weight(.semibold))
            .foregroundStyle(tide.primaryText)
            .frame(minWidth: TideLayout.touchMin, minHeight: TideLayout.touchMin, alignment: .leading)
            .contentShape(Rectangle())
    }
}

private struct TextEditorPillLabel: View {
    let text: String
    @Environment(\.tide) private var tide

    var body: some View {
        Text(verbatim: text)
            .font(Font.subheadline.weight(.semibold))
            .foregroundStyle(tide.primaryText)
            .lineLimit(1)
            .padding(.horizontal, TideSpace.l)
            .frame(minHeight: TideLayout.touchMin)
            .background(Capsule().fill(tide.surfaceElevated))
            .contentShape(Capsule())
    }
}

// MARK: - Title field

private struct TextEditorTitleField: View {
    @Binding var title: String
    let countLabel: String?
    let isOverLimit: Bool
    var focus: FocusState<TextEditorField?>.Binding

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            header
            field
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: TideSpace.s) {
            Text(verbatim: loc("Title"))
                .font(Font.footnote.weight(.semibold))
                .foregroundStyle(tide.primaryText)
                .accessibilityHidden(true)
            Spacer(minLength: TideSpace.s)
            countView
        }
    }

    @ViewBuilder
    private var countView: some View {
        if let countLabel: String = countLabel {
            Text(verbatim: countLabel)
                .font(Font.footnote.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(isOverLimit ? tide.danger : tide.secondaryText)
                .accessibilityLabel(Text(verbatim: loc.fmt("%@ characters in the title", countLabel)))
        }
    }

    private var field: some View {
        TextField(loc("Title"), text: $title, prompt: Text(verbatim: loc("Untitled text")))
            .tideDisplayFont(22, weight: .regular, italic: false, relativeTo: .title3)
            .foregroundStyle(tide.primaryText)
            .textInputAutocapitalization(.sentences)
            .submitLabel(.next)
            .focused(focus, equals: TextEditorField.title)
            .onSubmit {
                focus.wrappedValue = TextEditorField.body
            }
            .padding(.horizontal, TideSpace.l)
            .padding(.vertical, TideSpace.m)
            .frame(minHeight: 54)
            .background(
                RoundedRectangle(cornerRadius: TideRadius.control, style: .continuous)
                    .fill(tide.surface)
            )
            .accessibilityLabel(Text(verbatim: loc("Title")))
            .accessibilityHint(Text(verbatim: loc("Up to 100 characters")))
            .accessibilityIdentifier("editor.title")
    }
}

// MARK: - Body field

private struct TextEditorBodyField: View {
    @Binding var text: String
    var focus: FocusState<TextEditorField?>.Binding

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    /// The least the text box may be: about five lines.
    private static let minimumEditorHeight: CGFloat = 140

    init(text: Binding<String>, focus: FocusState<TextEditorField?>.Binding) {
        self._text = text
        self.focus = focus
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: loc("Text"))
                .font(Font.footnote.weight(.semibold))
                .foregroundStyle(tide.primaryText)
                .accessibilityHidden(true)
            editorBox
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var editorBox: some View {
        ZStack(alignment: .topLeading) {
            editor
            placeholder
        }
        .padding(.horizontal, 11)
        .padding(.vertical, TideSpace.s)
        .frame(minHeight: TextEditorBodyField.minimumEditorHeight, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: TideRadius.card, style: .continuous)
                .fill(tide.surface)
        )
    }

    private var editor: some View {
        TextEditor(text: $text)
            .tideDisplayFont(17, weight: .regular, italic: false, relativeTo: .body)
            .lineSpacing(TideFont.bodyLineSpacing)
            .foregroundStyle(tide.primaryText)
            .scrollContentBackground(.hidden)
            .focused(focus, equals: TextEditorField.body)
            .accessibilityLabel(Text(verbatim: loc("Text")))
            .accessibilityHint(Text(verbatim: loc("Paste or type up to 20,000 characters")))
            .accessibilityIdentifier("editor.body")
    }

    @ViewBuilder
    private var placeholder: some View {
        if text.isEmpty {
            Text(verbatim: loc("Paste or type something worth reading…"))
                .tideDisplayFont(17, weight: .regular, italic: false, relativeTo: .body)
                .foregroundStyle(tide.secondaryText)
                .padding(.horizontal, 5)
                .padding(.vertical, TideSpace.s)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

// MARK: - Bottom bar (counter, helper, buttons)

private struct TextEditorBottomBar: View {
    let editor: TextEditorModel
    /// True while the keyboard is up: adds "Done" at the end of the counter row.
    let showsDone: Bool
    let onDone: () -> Void
    let onSave: () -> Void
    let onSaveAndRead: () -> Void

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: TideSpace.m) {
                TextEditorCounterBar(
                    fraction: editor.counterFraction,
                    label: loc.fmt("%@ / %@ characters", loc.number(editor.bodyCharacterCount), loc.number(ReaderLimits.maxTextCharacters)),
                    isWarning: editor.isNearLimit
                )
                doneButton
            }
            helper
            TextEditorSaveButtons(
                canSave: editor.canSave,
                onSave: onSave,
                onSaveAndRead: onSaveAndRead
            )
            .padding(.top, TideSpace.m)
        }
        .padding(.horizontal, TideSpace.screenMargin)
        .padding(.top, showsDone ? TideSpace.s : TideSpace.m)
        .padding(.bottom, showsDone ? TideSpace.s : TideSpace.m)
        .background(tide.background.ignoresSafeArea(edges: .bottom))
        // Like the reader's controls: at the largest sizes the bar would leave no room for the text.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    /// Hides the keyboard. A 44 pt target drawn as a 32 pt pill (the negative padding lets the
    /// target overlap the empty space above and below instead of making the row taller).
    @ViewBuilder
    private var doneButton: some View {
        if showsDone {
            Button(action: onDone) {
                Text(verbatim: loc("Done"))
                    .font(Font.subheadline.weight(.semibold))
                    .foregroundStyle(tide.primaryText)
                    .lineLimit(1)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 32)
                    .background(Capsule().fill(tide.surfaceElevated))
                    .frame(minHeight: TideLayout.touchMin)
                    .contentShape(Rectangle())
            }
            .buttonStyle(TidePressScaleStyle())
            .padding(.vertical, -6)
            .accessibilityLabel(Text(verbatim: loc("Done")))
            .accessibilityHint(Text(verbatim: loc("Hides the keyboard")))
            .accessibilityIdentifier("editor.done")
        }
    }

    @ViewBuilder
    private var helper: some View {
        if let helper: TextEditorModel.Helper = editor.helper {
            TextEditorHelperLine(message: loc.editorHelper(helper), isError: editor.helperIsError)
                .padding(.top, 6)
        }
    }
}

private struct TextEditorHelperLine: View {
    let message: String
    let isError: Bool

    @Environment(\.tide) private var tide

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            if isError {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(Font.footnote)
                    .foregroundStyle(tide.danger)
                    .accessibilityHidden(true)
            }
            Text(verbatim: message)
                .font(Font.footnote.weight(.semibold))
                .foregroundStyle(isError ? tide.danger : tide.primaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The counter: a bar that fills like a tide (aqua, then Koi from 18,000) next to the exact count.
private struct TextEditorCounterBar: View {
    let fraction: Double
    let label: String
    let isWarning: Bool

    @Environment(\.tide) private var tide
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 6) {
                    bar
                    countText
                }
            } else {
                HStack(alignment: .center, spacing: TideSpace.m) {
                    bar
                    countText
                }
            }
        }
    }

    private var bar: some View {
        GeometryReader { (proxy: GeometryProxy) in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(tide.surfaceElevated)
                Capsule()
                    .fill(isWarning ? tide.pivot : tide.water)
                    .frame(width: fillWidth(in: proxy.size.width))
                    .animation(Animation.easeOut(duration: 0.2), value: fraction)
            }
        }
        .frame(height: 10)
        .accessibilityHidden(true)
    }

    private func fillWidth(in total: CGFloat) -> CGFloat {
        let clamped: CGFloat = CGFloat(min(max(fraction, 0.02), 1))
        return max(total * clamped, 0)
    }

    private var countText: some View {
        Text(verbatim: label)
            .font(Font.footnote.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(tide.primaryText)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("editor.counter")
    }
}

private struct TextEditorSaveButtons: View {
    let canSave: Bool
    let onSave: () -> Void
    let onSaveAndRead: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(Localization.self) private var loc

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: TideSpace.s) {
                    saveButton
                    saveAndReadButton
                }
            } else {
                HStack(spacing: 10) {
                    // "Saglabāt un lasīt" needs more than half of a small iPhone.
                    saveButton
                        .frame(maxWidth: loc.language == .en ? .infinity : 124)
                    saveAndReadButton
                }
            }
        }
    }

    private var saveButton: some View {
        Button(action: onSave) {
            Text(verbatim: loc("Save"))
        }
        .buttonStyle(TideSecondaryButtonStyle())
        .disabled(!canSave)
        .accessibilityHint(Text(verbatim: loc("Saves the text to your library")))
        .accessibilityIdentifier("editor.save")
    }

    private var saveAndReadButton: some View {
        Button(action: onSaveAndRead) {
            HStack(spacing: 6) {
                Image(systemName: "play.fill")
                    .font(Font.caption)
                    .accessibilityHidden(true)
                Text(verbatim: loc("Save & Read"))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
        .buttonStyle(TidePrimaryButtonStyle())
        .disabled(!canSave)
        .accessibilityLabel(Text(verbatim: loc("Save and read")))
        .accessibilityHint(Text(verbatim: loc("Saves the text and opens the reader")))
        .accessibilityIdentifier("editor.saveRead")
    }
}
