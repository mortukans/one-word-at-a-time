// LibraryViews.swift — the pieces of the library screen: header, card, notices, empty states.

import SwiftUI
import UIKit

// MARK: - Header

/// "Your library" with the prominent "+ Add text" capsule. At accessibility text sizes the
/// button moves under the headline.
struct LibraryHeaderView: View {
    let onAdd: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(Localization.self) private var loc

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: TideSpace.m) {
                    TideHeadline(loc("Your library"))
                    addButton
                }
            } else {
                // The Latvian headline and button do not fit side by side on a small iPhone.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: TideSpace.m) {
                        TideHeadline(loc("Your library"))
                        Spacer(minLength: TideSpace.s)
                        addButton
                    }
                    VStack(alignment: .leading, spacing: TideSpace.m) {
                        TideHeadline(loc("Your library"))
                        addButton
                    }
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
        .accessibilityLabel(Text(verbatim: loc("Add text")))
        .accessibilityHint(Text(verbatim: loc("Opens the editor for a new text")))
        .accessibilityIdentifier("library.add")
    }
}

private struct LibraryAddLabel: View {
    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    var body: some View {
        HStack(spacing: TideSpace.s) {
            Image(systemName: "plus")
                .font(Font.footnote.weight(.bold))
                .accessibilityHidden(true)
            Text(verbatim: loc("Add text"))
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
    @Environment(Localization.self) private var loc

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
        Text(verbatim: loc(row.stateLabel))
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
    @Environment(Localization.self) private var loc

    var body: some View {
        VStack(alignment: .leading, spacing: TideSpace.s) {
            Text(verbatim: loc("Your saved library couldn't be read."))
                .font(TideFont.label)
                .foregroundStyle(tide.primaryText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: loc("The file was damaged, so it has been set aside on this iPhone and a fresh library started. The built-in library is untouched."))
                .font(TideFont.meta)
                .foregroundStyle(tide.primaryText)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: onDismiss) {
                Text(verbatim: loc("Dismiss"))
            }
            .buttonStyle(TideTextButtonStyle(underlined: true))
            .accessibilityHint(Text(verbatim: loc("Hides this notice")))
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
    case noHistory
    case noMatches
}

struct LibraryEmptyView: View {
    let kind: LibraryEmptyKind
    let onAdd: () -> Void

    @Environment(Localization.self) private var loc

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
            LibraryBoatState(
                title: loc("Your words live here."),
                message: loc("Paste something worth reading, then make it yours.")
            )
        case .noSaved:
            EmptyStateView(
                lottie: nil,
                title: loc("Nothing saved yet."),
                message: loc("Bookmark a piece in Discover and it will wait for you here.")
            )
        case .noInProgress:
            EmptyStateView(
                lottie: nil,
                title: loc("Nothing in progress."),
                message: loc("Start a piece and it will keep your place here.")
            )
        case .noHistory:
            EmptyStateView(
                lottie: nil,
                title: loc("Nothing read yet."),
                message: loc("Start reading and your history shows up here.")
            )
        case .noMatches:
            LibraryBoatState(
                title: loc("No matches yet."),
                message: loc("Try another word.")
            )
        }
    }

    @ViewBuilder
    private var addButton: some View {
        switch kind {
        case .noTexts:
            Button(action: onAdd) {
                Text(verbatim: loc("Add your first text"))
            }
            .buttonStyle(TidePrimaryButtonStyle(fullWidth: false))
            .padding(.top, 28)
            .accessibilityHint(Text(verbatim: loc("Opens the editor for a new text")))
            .accessibilityIdentifier("library.empty.add")
        case .noSaved:
            EmptyView()
        case .noInProgress:
            EmptyView()
        case .noHistory:
            EmptyView()
        case .noMatches:
            EmptyView()
        }
    }
}

// MARK: - Boat on open water

/// The illustrated empty state: a boat on a band of water, then the headline and one line.
/// Built here (not with EmptyStateView) because the shared view sets its animation in a tile.
/// Give it the full row width — it pads its own text.
struct LibraryBoatState: View {
    let title: String
    let message: String

    @Environment(\.tide) private var tide

    var body: some View {
        VStack(spacing: 0) {
            LibraryBoatBand()
            TideHeadline(title, size: 36)
                .multilineTextAlignment(.center)
                .padding(.top, TideSpace.l)
                .padding(.horizontal, TideSpace.screenMargin)
            Text(verbatim: message)
                .font(TideFont.body)
                .lineSpacing(TideFont.bodyLineSpacing)
                .foregroundStyle(tide.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 300)
                .padding(.top, TideSpace.m)
                .padding(.horizontal, TideSpace.screenMargin)
        }
        .frame(maxWidth: .infinity)
    }
}

/// A sailboat bobbing on a band of waves that spans the full width and fades into the page
/// below, so no edge of the band is ever visible. Decorative.
struct LibraryBoatBand: View {
    @Environment(\.tide) private var tide
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var isRaised: Bool = false

    private static let waterHeight: CGFloat = 84
    private static let boatSize: CGFloat = 72
    /// How far the hull sits below the top of the wave band.
    private static let draught: CGFloat = 16

    var body: some View {
        VStack(spacing: 0) {
            boat
                .zIndex(0)
            water
                .zIndex(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, TideSpace.xl)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
        .onAppear {
            if !reduceMotion {
                isRaised = true
            }
        }
    }

    private var boat: some View {
        Image(systemName: "sailboat.fill")
            .font(Font.system(size: LibraryBoatBand.boatSize))
            .foregroundStyle(tide.primaryText)
            .rotationEffect(Angle.degrees(isRaised ? 3 : -3), anchor: UnitPoint.bottom)
            .offset(y: LibraryBoatBand.draught + (isRaised ? -4 : 2))
            .animation(bobAnimation, value: isRaised)
    }

    private var bobAnimation: Animation? {
        if reduceMotion {
            return nil
        }
        return Animation.easeInOut(duration: 2.2).repeatForever(autoreverses: true)
    }

    /// Waves on top, fading to nothing at the bottom: the water melts into the page ground.
    private var water: some View {
        WaveBand(height: LibraryBoatBand.waterHeight)
            .frame(maxWidth: .infinity)
            .mask(
                LinearGradient(
                    stops: [
                        Gradient.Stop(color: Color.black, location: 0),
                        Gradient.Stop(color: Color.black, location: 0.45),
                        Gradient.Stop(color: Color.black.opacity(0), location: 1)
                    ],
                    startPoint: UnitPoint.top,
                    endPoint: UnitPoint.bottom
                )
            )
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
    /// `horizontal: 0` lets the row's content reach both screen edges.
    func libraryPlainRow(top: CGFloat = 6, bottom: CGFloat = 6, horizontal: CGFloat = TideSpace.screenMargin) -> some View {
        return self
            .listRowInsets(EdgeInsets(top: top, leading: horizontal, bottom: bottom, trailing: horizontal))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }
}
