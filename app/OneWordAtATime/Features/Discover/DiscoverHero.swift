// DiscoverHero.swift — the featured hero card on Discover.
// The upper part (chips, title, summary) opens the piece's detail screen; "Read now" opens the
// reader directly. The two are siblings, never a button inside a link.

import SwiftUI

struct DiscoverHero: View {
    private let item: CatalogItem
    private let onRead: () -> Void

    @Environment(AppModel.self) private var model
    @Environment(Localization.self) private var loc

    init(item: CatalogItem, onRead: @escaping () -> Void) {
        self.item = item
        self.onRead = onRead
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            NavigationLink(value: Route.item(item.id)) {
                DiscoverHeroFace(item: item, meta: metaText)
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityHint(Text(verbatim: loc("Opens the details")))
            .accessibilityIdentifier("discover.hero")

            Spacer(minLength: TideSpace.xl)

            DiscoverHeroFooter(author: item.author, title: item.title, onRead: onRead)
        }
        .padding(22)
        .frame(maxWidth: .infinity, minHeight: 330, alignment: .topLeading)
        .background(DiscoverHeroGround())
        .clipShape(RoundedRectangle(cornerRadius: TideRadius.hero, style: .continuous))
    }

    private var metaText: String {
        let category: String = CatalogFormat.categoryName(for: item, model: model)
        let time: String = CatalogFormat.readingTime(for: item, model: model)
        return category + " · " + time
    }
}

/// Water with one slow wave along the bottom.
private struct DiscoverHeroGround: View {
    @Environment(\.tide) private var tide

    var body: some View {
        ZStack(alignment: .bottom) {
            tide.water
            WaveBand(height: 96, speed: 0.9, front: tide.waterDeep, showsBack: false)
        }
        .accessibilityHidden(true)
    }
}

private struct DiscoverHeroFace: View {
    let item: CatalogItem
    let meta: String

    @Environment(\.tide) private var tide

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            DiscoverHeroChips(meta: meta)
            TideHeadline(item.title, size: 52)
                .multilineTextAlignment(.leading)
                .minimumScaleFactor(0.6)
                .padding(.top, 22)
            Text(verbatim: item.summary)
                .font(Font.subheadline)
                .foregroundStyle(tide.primaryText)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 260, alignment: .leading)
                .padding(.top, 10)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

private struct DiscoverHeroChips: View {
    let meta: String

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(Localization.self) private var loc

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: TideSpace.s) {
                    chips
                }
            } else {
                HStack(spacing: TideSpace.s) {
                    chips
                }
            }
        }
    }

    @ViewBuilder
    private var chips: some View {
        TideChip(text: loc("Featured"), kind: TideChip.Kind.solid)
        TideChip(text: meta, kind: TideChip.Kind.onWater)
    }
}

private struct DiscoverHeroFooter: View {
    let author: String
    let title: String
    let onRead: () -> Void

    @Environment(\.tide) private var tide
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(Localization.self) private var loc

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: TideSpace.m) {
                    authorText
                    readButton
                }
            } else {
                HStack(alignment: .center, spacing: TideSpace.m) {
                    authorText
                    Spacer(minLength: 0)
                    readButton
                }
            }
        }
    }

    private var authorText: some View {
        Text(verbatim: author)
            .font(Font.footnote.weight(.medium))
            .foregroundStyle(tide.primaryText)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var readButton: some View {
        Button(action: onRead) {
            Text(verbatim: loc("Read now"))
        }
        .buttonStyle(DiscoverPillButtonStyle())
        .accessibilityLabel(Text(verbatim: loc.fmt("Read now: %@", title)))
        .accessibilityIdentifier("discover.hero.read")
    }
}

// MARK: - Small pill button ("Read now")

/// 44 pt capsule in `actionFill` with `onAction` text.
struct DiscoverPillButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        return DiscoverPillButtonBody(configuration: configuration)
    }
}

private struct DiscoverPillButtonBody: View {
    let configuration: ButtonStyleConfiguration

    @Environment(\.tide) private var tide

    var body: some View {
        configuration.label
            .font(TideFont.label)
            .foregroundStyle(tide.onAction)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 20)
            .frame(minHeight: TideLayout.touchMin)
            .background(Capsule().fill(tide.actionFill))
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? TideMotion.pressScale : 1.0)
            .animation(TideMotion.press, value: configuration.isPressed)
    }
}
