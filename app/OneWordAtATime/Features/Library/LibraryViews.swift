// LibraryViews.swift — the pieces of the library screen: header, card, notices, empty states.

import SwiftUI
import UIKit

// MARK: - Header

/// "Your library" with the prominent "+ Add text" capsule. At accessibility text sizes the
/// button moves under the headline.
struct LibraryHeaderView: View {
    let onAdd: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: TideSpace.m) {
                    TideHeadline("Your library")
                    addButton
                }
            } else {
                HStack(alignment: .center, spacing: TideSpace.m) {
                    TideHeadline("Your library")
                    Spacer(minLength: TideSpace.s)
                    addButton
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var addButton: some View {
        Button(action: onAdd) {
            LibraryAddLabel()
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityLabel(Text("Add text"))
        .accessibilityHint(Text("Opens the editor for a new text"))
        .accessibilityIdentifier("library.add")
    }
}

private struct LibraryAddLabel: View {
    @Environment(\.tide) private var tide

    var body: some View {
        HStack(spacing: TideSpace.s) {
            Image(systemName: "plus")
                .font(Font.footnote.weight(.bold))
                .accessibilityHidden(true)
            Text("Add text")
                .font(Font.subheadline.weight(.semibold))
                .lineLimit(1)
        }
        .foregroundStyle(tide.onAction)
        .padding(.leading, 14)
        .padding(.trailing, 18)
        .frame(minHeight: TideLayout.touchMin)
        .background(Capsule().fill(tide.actionFill))
        .contentShape(Capsule())
    }
}

// MARK: - Card

/// One library card: a vertical tide capsule as progress, then title + state, preview and meta.
struct LibraryCardView: View {
    let row: LibraryRowModel

    @Environment(\.tide) private var tide
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        TideCard(padding: TideSpace.l) {
            HStack(alignment: .top, spacing: 14) {
                TideCapsule(progress: row.fraction, width: 44, height: 92)
                texts
            }
        }
    }

    private var texts: some View {
        VStack(alignment: .leading, spacing: TideSpace.xs) {
            titleLine
            previewText
            metaText
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var titleLine: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 2) {
                    titleText
                    stateText
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: TideSpace.s) {
                    titleText
                    Spacer(minLength: TideSpace.s)
                    stateText
                }
            }
        }
    }

    private var titleText: some View {
        Text(verbatim: row.title)
            .font(Font.body.weight(.semibold))
            .foregroundStyle(tide.primaryText)
            .multilineTextAlignment(.leading)
            .lineLimit(2)
    }

    private var stateText: some View {
        Text(verbatim: row.stateLabel)
            .font(Font.caption.weight(.bold))
            .foregroundStyle(tide.accentText)
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize()
    }

    private var previewText: some View {
        Text(verbatim: row.preview)
            .tideDisplayFont(14, weight: .regular, italic: false, relativeTo: .subheadline)
            .lineSpacing(2)
            .foregroundStyle(tide.secondaryText)
            .multilineTextAlignment(.leading)
            .lineLimit(2)
    }

    private var metaText: some View {
        Text(verbatim: row.meta)
            .font(Font.caption)
            .foregroundStyle(tide.secondaryText)
            .multilineTextAlignment(.leading)
            .padding(.top, 2)
    }
}

// MARK: - Unreadable-file notice

/// Shown once per launch when the saved library file could not be read.
struct LibraryLoadNotice: View {
    let onDismiss: () -> Void

    @Environment(\.tide) private var tide

    var body: some View {
        VStack(alignment: .leading, spacing: TideSpace.s) {
            Text("Your saved library couldn't be read.")
                .font(TideFont.label)
                .foregroundStyle(tide.primaryText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text("The file was damaged, so it has been set aside on this iPhone and a fresh library started. The built-in library is untouched.")
                .font(TideFont.meta)
                .foregroundStyle(tide.primaryText)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: onDismiss) {
                Text("Dismiss")
            }
            .buttonStyle(TideTextButtonStyle(underlined: true))
            .accessibilityHint(Text("Hides this notice"))
        }
        .padding(TideSpace.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: TideRadius.card, style: .continuous)
                .fill(tide.surfaceElevated)
        )
    }
}

// MARK: - Empty states

enum LibraryEmptyKind {
    case noTexts
    case noSaved
    case noInProgress
    case noMatches
}

struct LibraryEmptyView: View {
    let kind: LibraryEmptyKind
    let onAdd: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            state
            addButton
        }
        .frame(maxWidth: .infinity)
        .padding(.top, TideSpace.xl)
    }

    @ViewBuilder
    private var state: some View {
        switch kind {
        case .noTexts:
            EmptyStateView(
                lottie: TideLottie.paperBoat.rawValue,
                title: "Your words live here.",
                message: "Paste something worth reading, then make it yours."
            )
        case .noSaved:
            EmptyStateView(
                lottie: nil,
                title: "Nothing saved yet.",
                message: "Bookmark a piece in Discover and it will wait for you here."
            )
        case .noInProgress:
            EmptyStateView(
                lottie: nil,
                title: "Nothing in progress.",
                message: "Start a piece and it will keep your place here."
            )
        case .noMatches:
            EmptyStateView(
                lottie: TideLottie.paperBoat.rawValue,
                title: "No matches yet.",
                message: "Try another word."
            )
        }
    }

    @ViewBuilder
    private var addButton: some View {
        switch kind {
        case .noTexts:
            Button(action: onAdd) {
                Text("Add your first text")
            }
            .buttonStyle(TidePrimaryButtonStyle(fullWidth: false))
            .padding(.top, 28)
            .accessibilityHint(Text("Opens the editor for a new text"))
            .accessibilityIdentifier("library.empty.add")
        case .noSaved:
            EmptyView()
        case .noInProgress:
            EmptyView()
        case .noMatches:
            EmptyView()
        }
    }
}

// MARK: - Share

struct LibraryShareItem: Identifiable {
    let id: UUID = UUID()
    let text: String
}

/// The system share sheet for a text's plain body (used by the swipe action; the context menu
/// uses ShareLink).
struct LibraryShareSheet: UIViewControllerRepresentable {
    let text: String

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let items: [Any] = [text]
        return UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {
    }
}

// MARK: - List row styling

extension View {
    /// A card-style row: no separator, no row background, screen margins on both sides.
    func libraryPlainRow(top: CGFloat = 6, bottom: CGFloat = 6) -> some View {
        return self
            .listRowInsets(EdgeInsets(top: top, leading: TideSpace.screenMargin, bottom: bottom, trailing: TideSpace.screenMargin))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }
}
