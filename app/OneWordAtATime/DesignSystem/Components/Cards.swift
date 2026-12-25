// Cards.swift — small pieces the screens share.
//
//   TideCard { … }
//   StatTile(value: "4 min", label: "at 250 WPM", highlighted: false)
//   GenreTile(name: "Poems", count: 3, initial: "P", tintIndex: 1) { … }
//   ProgressRowStatus(progress: progress, isBookmarked: true)
//   EmptyStateView(lottie: TideLottie.paperBoat.rawValue, title: "Your words live here.",
//                  message: "Paste something worth reading, then make it yours.",
//                  buttonTitle: "Add your first text") { … }
//   SectionHeader("Explore by genre")

import SwiftUI

// MARK: - Card

/// A surface card: radius 24, card shadow.
struct TideCard<Content: View>: View {
    private let padding: CGFloat
    private let content: Content

    @Environment(\.tide) private var tide

    init(padding: CGFloat = TideSpace.l, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: TideRadius.card, style: .continuous)
                    .fill(tide.surface)
            )
            .tideCardShadow()
    }
}

// MARK: - Stat tile

/// A small figure with a caption ("612" / "words"). `highlighted` is the aqua tile
/// ("42%" / "read so far"); its text stays `primaryText`, never Foam.
struct StatTile: View {
    private let value: String
    private let label: String
    private let highlighted: Bool

    @Environment(\.tide) private var tide

    init(value: String, label: String, highlighted: Bool) {
        self.value = value
        self.label = label
        self.highlighted = highlighted
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: value)
                .font(TideFont.section)
                .foregroundStyle(tide.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(verbatim: label)
                .font(TideFont.meta)
                .foregroundStyle(highlighted ? tide.primaryText : tide.secondaryText)
                .lineLimit(2)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, TideSpace.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: TideRadius.control, style: .continuous)
                .fill(highlighted ? tide.water : tide.surface)
        )
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Genre tile

/// A genre button: name, count, and a large italic initial as its symbol.
/// `tintIndex` (the genre's position) varies the ground quietly between three palette colours.
struct GenreTile: View {
    private let name: String
    private let count: Int
    private let initial: String
    private let tintIndex: Int
    private let action: () -> Void

    @Environment(Localization.self) private var loc

    init(name: String, count: Int, initial: String, tintIndex: Int, action: @escaping () -> Void) {
        self.name = name
        self.count = count
        self.initial = initial
        self.tintIndex = tintIndex
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            GenreTileFace(name: name, countText: countText, initial: initial, tintIndex: tintIndex)
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityLabel(Text(verbatim: name + ", " + countText))
    }

    private var countText: String {
        return "\(count) " + loc.piecesUnit(count)
    }
}

private struct GenreTileFace: View {
    let name: String
    let countText: String
    let initial: String
    let tintIndex: Int

    @Environment(\.tide) private var tide

    /// The canvas order: white, mist, shallows, white, mist, white, shallows, mist, …
    private static let pattern: [Int] = [0, 1, 2, 0, 1, 0, 2, 1, 0, 2, 1, 0]

    private var fill: Color {
        let count: Int = GenreTileFace.pattern.count
        let wrapped: Int = ((tintIndex % count) + count) % count
        switch GenreTileFace.pattern[wrapped] {
        case 0:
            return tide.surface
        case 1:
            return tide.surfaceElevated
        default:
            return tide.tint
        }
    }

    var body: some View {
        HStack(alignment: .center, spacing: TideSpace.s) {
            // The name takes the room it needs; a long one slides over the pale initial.
            labels
                .layoutPriority(1)
                .zIndex(1)
            symbol
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.leading, TideSpace.l)
        .padding(.trailing, TideSpace.s)
        .frame(maxWidth: .infinity, minHeight: 76)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(fill)
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var labels: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: name)
                .font(TideFont.label)
                .foregroundStyle(tide.primaryText)
                .multilineTextAlignment(.leading)
                // A single long word ("Tautasdziesmas") shrinks a little instead of breaking.
                .lineLimit(name.contains(" ") ? 2 : 1)
                .minimumScaleFactor(0.7)
            Text(verbatim: countText)
                .font(Font.caption)
                .foregroundStyle(tide.secondaryText)
        }
        .padding(.vertical, TideSpace.s)
    }

    private var symbol: some View {
        Text(verbatim: initial)
            .font(TideFont.display(64, weight: .light, italic: true))
            .foregroundStyle(tide.accentText.opacity(0.45))
            .lineLimit(1)
            .fixedSize()
            .frame(height: 76)
            .accessibilityHidden(true)
    }
}

// MARK: - Row status

/// The trailing status of a list row: a progress bar with its percentage, or "Read" with a check,
/// plus a bookmark glyph when saved. Never colour-only; draws nothing when there is nothing to say.
struct ProgressRowStatus: View {
    private let progress: ReadingProgress?
    private let isBookmarked: Bool

    @Environment(\.tide) private var tide
    @Environment(Localization.self) private var loc

    init(progress: ReadingProgress?, isBookmarked: Bool) {
        self.progress = progress
        self.isBookmarked = isBookmarked
    }

    private enum Status {
        case nothing
        case inProgress(Double)
        case read
    }

    private var status: Status {
        guard let progress: ReadingProgress = progress else { return Status.nothing }
        if progress.isCompleted {
            return Status.read
        }
        if progress.isStarted {
            return Status.inProgress(progress.fraction)
        }
        return Status.nothing
    }

    /// 1...99 for anything started and unfinished, so "0%" and "100%" never show for a part-read text.
    nonisolated static func percent(for fraction: Double) -> Int {
        let raw: Int = Int((min(max(fraction, 0), 1) * 100).rounded())
        return min(max(raw, 1), 99)
    }

    var body: some View {
        HStack(spacing: TideSpace.s) {
            statusView
            if isBookmarked {
                Image(systemName: "bookmark.fill")
                    .font(Font.footnote.weight(.semibold))
                    .foregroundStyle(tide.accentText)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: spokenLabel))
        .accessibilityHidden(spokenLabel.isEmpty)
    }

    private var statusView: some View {
        Group {
            switch status {
            case .nothing:
                EmptyView()
            case .inProgress(let fraction):
                ProgressRowBar(fraction: fraction, percent: ProgressRowStatus.percent(for: fraction))
            case .read:
                Label {
                    Text(verbatim: loc("Read"))
                } icon: {
                    Image(systemName: "checkmark")
                }
                .labelStyle(.titleAndIcon)
                .font(Font.caption.weight(.semibold))
                .foregroundStyle(tide.accentText)
            }
        }
    }

    private var spokenLabel: String {
        var parts: [String] = []
        switch status {
        case .nothing:
            break
        case .inProgress(let fraction):
            parts.append("\(ProgressRowStatus.percent(for: fraction)) percent read")
        case .read:
            parts.append(loc("Read"))
        }
        if isBookmarked {
            parts.append(loc("Saved"))
        }
        return parts.joined(separator: ", ")
    }
}

private struct ProgressRowBar: View {
    let fraction: Double
    let percent: Int

    @Environment(\.tide) private var tide

    var body: some View {
        HStack(spacing: 6) {
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(tide.surfaceElevated)
                Capsule()
                    .fill(tide.accentText)
                    .frame(width: max(40 * CGFloat(min(max(fraction, 0), 1)), 4))
            }
            .frame(width: 40, height: 4)
            Text(verbatim: "\(percent)%")
                .font(Font.caption.weight(.semibold))
                .foregroundStyle(tide.accentText)
                .monospacedDigit()
        }
    }
}

// MARK: - Empty state (S09)

/// The single pattern for every empty / error state: an optional illustration, a headline with an
/// italic last word, one line of body and at most one primary button.
struct EmptyStateView: View {
    private let lottie: String?
    private let title: String
    private let message: String
    private let buttonTitle: String?
    private let action: (() -> Void)?

    @Environment(\.tide) private var tide

    init(
        lottie: String?,
        title: String,
        message: String,
        buttonTitle: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.lottie = lottie
        self.title = title
        self.message = message
        self.buttonTitle = buttonTitle
        self.action = action
    }

    var body: some View {
        VStack(spacing: 0) {
            illustration
            TideHeadline(title, size: 36)
                .multilineTextAlignment(.center)
                .padding(.top, TideSpace.xl)
            Text(verbatim: message)
                .font(TideFont.body)
                .lineSpacing(TideFont.bodyLineSpacing)
                .foregroundStyle(tide.secondaryText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 300)
                .padding(.top, TideSpace.m)
            button
        }
        .padding(.horizontal, TideSpace.screenMargin)
        .frame(maxWidth: .infinity)
    }

    private var illustration: some View {
        Group {
            if let lottie: String = lottie {
                LoopingLottie(name: lottie)
                    .frame(width: 240, height: 176)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, TideSpace.l)
                    .background(
                        RoundedRectangle(cornerRadius: TideRadius.sheet, style: .continuous)
                            .fill(tide.surfaceElevated)
                    )
            }
        }
    }

    private var button: some View {
        Group {
            if let buttonTitle = buttonTitle, let action = action {
                Button(action: action) {
                    Text(verbatim: buttonTitle)
                }
                .buttonStyle(TidePrimaryButtonStyle(fullWidth: false))
                .padding(.top, 28)
            }
        }
    }
}

// MARK: - Section header

/// A section title in the display serif, with an optional trailing value or action
/// ("All reads" … "Featured").
struct SectionHeader: View {
    private let title: String
    private let trailing: String?
    private let trailingAction: (() -> Void)?

    @Environment(\.tide) private var tide

    init(_ title: String, trailing: String? = nil, trailingAction: (() -> Void)? = nil) {
        self.title = title
        self.trailing = trailing
        self.trailingAction = trailingAction
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: TideSpace.m) {
            Text(verbatim: title)
                .font(TideFont.section)
                .foregroundStyle(tide.primaryText)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: TideSpace.s)
            trailingView
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var trailingView: some View {
        Group {
            if let trailing: String = trailing {
                if let trailingAction = trailingAction {
                    Button(action: trailingAction) {
                        Text(verbatim: trailing)
                    }
                    .buttonStyle(TideTextButtonStyle())
                } else {
                    Text(verbatim: trailing)
                        .font(TideFont.label)
                        .foregroundStyle(tide.accentText)
                }
            }
        }
    }
}
