// ContentDetailScreen.swift — S03. One bundled piece: what it is, how long it takes, a preview,
// and the way into the reader. Nothing here needs the network.

import SwiftUI

struct ContentDetailScreen: View {
    private let itemID: String

    @Environment(AppModel.self) private var model
    @Environment(AppRouter.self) private var router
    @Environment(\.tide) private var tide

    init(itemID: String) {
        self.itemID = itemID
    }

    var body: some View {
        content
            .background(tide.background.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(Visibility.visible, for: .navigationBar)
            // Solid backdrop: nothing scrolls unbacked behind the status bar or the back button.
            .toolbarBackground(tide.background, for: .navigationBar)
            .toolbarBackground(Visibility.visible, for: .navigationBar)
    }

    @ViewBuilder
    private var content: some View {
        if let item: CatalogItem = model.catalog.item(id: itemID),
           let readable: ReadableContent = ContentDetailScreen.load(item, catalog: model.catalog) {
            ContentDetailLoadedView(item: item, content: readable)
        } else {
            ContentDetailMissingView(onBack: goBack)
        }
    }

    private func goBack() {
        router.pop()
    }

    /// Nil when the body is missing or empty: the screen then shows its "missing" state.
    private static func load(_ item: CatalogItem, catalog: CatalogRepository) -> ReadableContent? {
        do {
            return try catalog.readable(item)
        } catch {
            return nil
        }
    }

    /// The first `limit` characters or so, cut at a word boundary. `truncated` is false when the
    /// whole text fits.
    nonisolated static func preview(of body: String, limit: Int = 400) -> (text: String, truncated: Bool) {
        let trimmed: String = body.trimmingCharacters(in: .whitespacesAndNewlines)
        let characters: [Character] = Array(trimmed)
        if characters.count <= limit {
            return (text: trimmed, truncated: false)
        }
        var end: Int = limit
        let floor: Int = limit / 2
        var index: Int = limit
        while index > floor {
            let character: Character = characters[index]
            if character == " " || character == "\n" || character == "\t" {
                end = index
                break
            }
            index -= 1
        }
        let cut: String = String(characters[0..<end]).trimmingCharacters(in: .whitespacesAndNewlines)
        return (text: cut + "…", truncated: true)
    }
}

// MARK: - Missing (S09)

private struct ContentDetailMissingView: View {
    let onBack: () -> Void

    @Environment(Localization.self) private var loc

    var body: some View {
        ScrollView {
            EmptyStateView(
                lottie: TideLottie.paperBoat.rawValue,
                title: loc("This text is missing."),
                message: loc("It could not be opened. It may not be part of this version of the app."),
                buttonTitle: loc("Back"),
                action: onBack
            )
            .padding(.top, TideSpace.xxl)
        }
        .accessibilityIdentifier("detail.missing")
    }
}

// MARK: - Loaded

private struct ContentDetailLoadedView: View {
    let item: CatalogItem
    let content: ReadableContent

    @Environment(AppModel.self) private var model
    @Environment(AppRouter.self) private var router
    @Environment(Localization.self) private var loc
    @Environment(\.tide) private var tide

    @State private var showsAbout: Bool = false
    @State private var confirmsRestart: Bool = false
    @State private var showsNarration: Bool = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ContentDetailTopRow(
                    categoryName: CatalogFormat.categoryName(for: item, model: model),
                    isBookmarked: model.library.isBookmarked(item.id),
                    onToggleBookmark: toggleBookmark
                )
                ContentDetailTitle(title: item.title, author: item.author)
                    .padding(.top, TideSpace.m)
                stats
                    .padding(.top, 20)
                ContentDetailActions(
                    primaryTitle: primaryTitle,
                    showsRestart: isInProgress,
                    onPrimary: openReader,
                    onRestart: askRestart
                )
                .padding(.top, 20)
                if NarrationCatalog.hasNarration(item.id) {
                    listenButton
                        .padding(.top, TideSpace.s)
                }
                ContentDetailPreview(source: content.body)
                    .padding(.top, TideSpace.xl)
                ContentDetailSummary(summary: item.summary)
                ContentDetailAbout(item: item, isExpanded: $showsAbout)
                    .padding(.top, 20)
            }
            .padding(.horizontal, TideSpace.screenMargin)
            .padding(.top, TideSpace.s)
            .padding(.bottom, TideSpace.xl)
        }
        .confirmationDialog(
            Text(verbatim: loc("Start from the beginning?")),
            isPresented: $confirmsRestart,
            titleVisibility: .visible
        ) {
            Button(loc("Read from beginning"), role: .destructive) {
                restart()
            }
            Button(loc("Cancel"), role: .cancel) {}
        } message: {
            Text(verbatim: loc("Your saved position in this text will be replaced."))
        }
        .fullScreenCover(isPresented: $showsNarration) {
            ListenReadView(
                title: item.title,
                itemID: item.id,
                bodyText: content.body,
                voices: NarrationCatalog.voices(for: item.id),
                onClose: { showsNarration = false }
            )
            .environment(model)
            .environment(loc)
            .tideTheme(model.preferences.theme)
        }
    }

    private var listenButton: some View {
        Button(action: { showsNarration = true }) {
            HStack(spacing: 10) {
                Image(systemName: "headphones")
                    .accessibilityHidden(true)
                Text(verbatim: loc("Listen"))
            }
            .font(Font.callout.weight(.semibold))
            .foregroundStyle(tide.accentText)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(
                RoundedRectangle(cornerRadius: TideRadius.card, style: .continuous)
                    .fill(tide.surfaceElevated)
            )
            .contentShape(RoundedRectangle(cornerRadius: TideRadius.card, style: .continuous))
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityLabel(Text(verbatim: loc("Listen to the narration")))
        .accessibilityIdentifier("detail.listen")
    }

    // MARK: State

    private var progress: ReadingProgress? {
        return model.progress(for: content)
    }

    private var isCompleted: Bool {
        return progress?.isCompleted ?? false
    }

    /// Started and not finished: there is a position that "Read from beginning" would discard.
    private var isInProgress: Bool {
        guard let progress: ReadingProgress = progress else { return false }
        return progress.isStarted && !progress.isCompleted
    }

    private var primaryTitle: String {
        if isCompleted {
            return loc("Read again")
        }
        if isInProgress {
            return loc("Continue reading")
        }
        return loc("Start reading")
    }

    private var stats: some View {
        let words: Int = model.catalog.wordCount(for: item)
        let wpm: Int = model.preferences.wpm
        return ContentDetailStats(
            timeLabel: loc.readingTimeLabel(wordCount: words, wpm: wpm, short: true),
            wpm: wpm,
            wordCount: words,
            isInProgress: isInProgress,
            isCompleted: isCompleted,
            fraction: progress?.fraction ?? 0
        )
    }

    // MARK: Actions

    private func toggleBookmark() {
        model.library.toggleBookmark(item.id)
    }

    private func openReader() {
        router.openReader(content, model: model)
    }

    private func askRestart() {
        confirmsRestart = true
    }

    private func restart() {
        router.openReader(content, model: model, fromBeginning: true)
    }
}

// MARK: - Top row: category chip + bookmark

private struct ContentDetailTopRow: View {
    let categoryName: String
    let isBookmarked: Bool
    let onToggleBookmark: () -> Void

    @Environment(Localization.self) private var loc

    var body: some View {
        HStack(alignment: .center, spacing: TideSpace.m) {
            TideChip(text: categoryName, kind: TideChip.Kind.water)
                .accessibilityLabel(Text(verbatim: loc.fmt("Genre: %@", categoryName)))
            Spacer(minLength: 0)
            ContentDetailBookmarkButton(isBookmarked: isBookmarked, action: onToggleBookmark)
        }
    }
}

/// `bookmark_splash` driven by state: 0 = outline, 1 = saved. The animation is drawn in ink, so in
/// the dark theme the button sits on aqua to keep the glyph visible.
private struct ContentDetailBookmarkButton: View {
    let isBookmarked: Bool
    let action: () -> Void

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    var body: some View {
        Button(action: action) {
            ProgressLottie(
                name: TideLottie.bookmarkSplash.rawValue,
                progress: isBookmarked ? 1 : 0,
                duration: 0.6,
                animatesBackward: false
            )
            .frame(width: 44, height: 44)
            .background(Circle().fill(ground))
            .contentShape(Circle())
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityLabel(Text(verbatim: isBookmarked ? loc("Remove bookmark") : loc("Add bookmark")))
        .accessibilityValue(Text(verbatim: isBookmarked ? loc("Saved") : loc("Not saved")))
        .accessibilityIdentifier("detail.bookmark")
    }

    private var ground: Color {
        return tide.isDark ? TideBrand.aqua : tide.surfaceElevated
    }
}

// MARK: - Title

private struct ContentDetailTitle: View {
    let title: String
    let author: String

    @Environment(\.tide) private var tide

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TideHeadline(title, size: 48)
                .minimumScaleFactor(0.6)
            Text(verbatim: author)
                .font(Font.subheadline)
                .foregroundStyle(tide.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Stat tiles

private struct ContentDetailStats: View {
    let timeLabel: String
    let wpm: Int
    let wordCount: Int
    let isInProgress: Bool
    let isCompleted: Bool
    let fraction: Double

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(Localization.self) private var loc

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 10) {
                    tiles
                }
            } else {
                HStack(alignment: .top, spacing: 10) {
                    tiles
                }
            }
        }
    }

    @ViewBuilder
    private var tiles: some View {
        StatTile(value: timeLabel, label: loc.atWpm(wpm), highlighted: false)
        StatTile(value: "\(wordCount)", label: loc.wordsUnit(wordCount), highlighted: false)
        if isCompleted {
            StatTile(value: loc("Read"), label: loc("to the end"), highlighted: true)
        } else if isInProgress {
            StatTile(
                value: "\(ProgressRowStatus.percent(for: fraction))%",
                label: loc("read so far"),
                highlighted: true
            )
        }
    }
}

// MARK: - Actions

private struct ContentDetailActions: View {
    let primaryTitle: String
    let showsRestart: Bool
    let onPrimary: () -> Void
    let onRestart: () -> Void

    @Environment(Localization.self) private var loc

    var body: some View {
        VStack(spacing: TideSpace.xs) {
            Button(action: onPrimary) {
                HStack(spacing: 10) {
                    Image(systemName: "play.fill")
                        .accessibilityHidden(true)
                    Text(verbatim: primaryTitle)
                }
            }
            .buttonStyle(TidePrimaryButtonStyle())
            .accessibilityLabel(Text(verbatim: primaryTitle))
            .accessibilityIdentifier("detail.start")

            if showsRestart {
                Button(action: onRestart) {
                    Text(verbatim: loc("Read from beginning"))
                }
                .buttonStyle(TideTextButtonStyle(underlined: true))
                .accessibilityIdentifier("detail.restart")
            }
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Preview

/// The opening of the text as an ordinary serif paragraph that fades out at the bottom.
private struct ContentDetailPreview: View {
    let source: String

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    var body: some View {
        let preview: (text: String, truncated: Bool) = ContentDetailScreen.preview(of: source)
        return Text(verbatim: preview.text)
            .font(TideFont.preview)
            .lineSpacing(TideFont.previewLineSpacing)
            .foregroundStyle(tide.primaryText)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .mask {
                ContentDetailFade(fades: preview.truncated)
            }
            .accessibilityLabel(Text(verbatim: loc("Preview. ") + preview.text))
    }
}

private struct ContentDetailFade: View {
    let fades: Bool

    var body: some View {
        LinearGradient(
            gradient: Gradient(stops: stops),
            startPoint: UnitPoint.top,
            endPoint: UnitPoint.bottom
        )
    }

    private var stops: [Gradient.Stop] {
        if fades {
            return [
                Gradient.Stop(color: Color.black, location: 0),
                Gradient.Stop(color: Color.black, location: 0.5),
                Gradient.Stop(color: Color.black.opacity(0), location: 1)
            ]
        }
        return [
            Gradient.Stop(color: Color.black, location: 0),
            Gradient.Stop(color: Color.black, location: 1)
        ]
    }
}

// MARK: - Summary

private struct ContentDetailSummary: View {
    let summary: String

    @Environment(\.tide) private var tide

    var body: some View {
        Group {
            if !summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(verbatim: summary)
                    .font(TideFont.body)
                    .lineSpacing(TideFont.bodyLineSpacing)
                    .foregroundStyle(tide.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, TideSpace.l)
            }
        }
    }
}

// MARK: - About this text

private struct ContentDetailAbout: View {
    let item: CatalogItem
    @Binding var isExpanded: Bool

    @Environment(\.tide) private var tide
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(Localization.self) private var loc

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            rule
            Button(action: { isExpanded.toggle() }) {
                header
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityLabel(Text(verbatim: loc("About this text")))
            .accessibilityValue(Text(verbatim: isExpanded ? loc("Expanded") : loc("Collapsed")))
            .accessibilityIdentifier("detail.about")
            if isExpanded {
                details
            }
            rule
        }
    }

    private var rule: some View {
        Rectangle()
            .fill(tide.border)
            .frame(height: 1)
            .accessibilityHidden(true)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: TideSpace.m) {
            Text(verbatim: loc("About this text"))
                .font(TideFont.label)
                .foregroundStyle(tide.primaryText)
            Spacer(minLength: TideSpace.s)
            if !dynamicTypeSize.isAccessibilitySize {
                Text(verbatim: shortCredit)
                    .font(TideFont.meta)
                    .foregroundStyle(tide.secondaryText)
                    .lineLimit(1)
            }
            Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                .font(Font.caption.weight(.bold))
                .foregroundStyle(tide.secondaryText)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: TideSpace.m) {
            ContentDetailAboutLine(label: loc("Author"), value: item.author)
            ContentDetailAboutLine(label: loc("Source"), value: sourceLabel)
            ContentDetailAboutLine(label: loc("License"), value: item.license)
            if let link: String = item.sourceUrl, !link.isEmpty {
                ContentDetailAboutLine(label: loc("Link"), value: link)
            }
        }
        .padding(.bottom, TideSpace.l)
    }

    private var isOriginal: Bool {
        return item.sourceType.lowercased() == "original"
    }

    private var sourceLabel: String {
        if isOriginal {
            return loc("Original, written for One Word at a Time")
        }
        return item.sourceType.capitalized
    }

    private var shortCredit: String {
        if isOriginal {
            return loc("Original · rights retained")
        }
        return item.sourceType.capitalized
    }
}

private struct ContentDetailAboutLine: View {
    let label: String
    let value: String

    @Environment(\.tide) private var tide

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: label)
                .font(Font.caption.weight(.semibold))
                .foregroundStyle(tide.accentText)
            Text(verbatim: value)
                .font(TideFont.meta)
                .foregroundStyle(tide.primaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
