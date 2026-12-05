// TideTabBar.swift — the floating pill tab bar (spec §4).
//
// Build the shell as a `TabView(selection:)` with the system bar hidden
// (`.toolbar(.hidden, for: .tabBar)` on each tab's content) and overlay this at the bottom:
//
//   .overlay(alignment: .bottom) {
//       TideTabBar(selection: $tab)   // sits on the bottom safe area: 34 pt above the edge on
//   }                                 // Face ID iPhones; add padding on home-button devices
//
// Hide it in the reader.

import SwiftUI

enum AppTab: String, CaseIterable, Identifiable {
    case discover, library, settings

    var id: String {
        return rawValue
    }

    var title: String {
        switch self {
        case .discover:
            return "Discover"
        case .library:
            return "My Library"
        case .settings:
            return "Settings"
        }
    }

    var systemImage: String {
        switch self {
        case .discover:
            return "book"
        case .library:
            return "books.vertical"
        case .settings:
            return "gearshape"
        }
    }
}

/// A floating pill, 64 pt high. The active tab expands into an aqua capsule with icon + label;
/// inactive tabs are icon-only (with spoken labels). Labels drop at accessibility text sizes.
struct TideTabBar: View {
    @Binding private var selection: AppTab

    @Environment(\.tide) private var tide
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(Localization.self) private var loc
    @Namespace private var capsuleNamespace

    init(selection: Binding<AppTab>) {
        self._selection = selection
    }

    static let itemHeight: CGFloat = 52
    static let inset: CGFloat = 6

    var body: some View {
        HStack(spacing: TideSpace.xs) {
            ForEach(AppTab.allCases) { (tab: AppTab) in
                TideTabBarItem(
                    tab: tab,
                    isSelected: tab == selection,
                    showsLabel: !dynamicTypeSize.isAccessibilitySize,
                    inactiveColor: inactiveColor,
                    namespace: capsuleNamespace,
                    action: { select(tab) }
                )
            }
        }
        .padding(TideTabBar.inset)
        .frame(height: TideLayout.tabBarHeight)
        .background(Capsule().fill(pillColor))
        .tideFloatingShadow()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: loc("Tabs")))
    }

    /// Abyss in light and sepia; `surfaceElevated` in dark.
    private var pillColor: Color {
        return tide.isDark ? tide.surfaceElevated : TideBrand.abyss
    }

    /// Foam on Abyss; `primaryText` (Foam) on the dark pill.
    private var inactiveColor: Color {
        return tide.isDark ? tide.primaryText : TideBrand.foam
    }

    private func select(_ tab: AppTab) {
        guard tab != selection else { return }
        TideHaptics.selection()
        if reduceMotion {
            selection = tab
        } else {
            withAnimation(TideMotion.tab) {
                selection = tab
            }
        }
    }
}

private struct TideTabBarItem: View {
    let tab: AppTab
    let isSelected: Bool
    let showsLabel: Bool
    let inactiveColor: Color
    let namespace: Namespace.ID
    let action: () -> Void

    @Environment(Localization.self) private var loc

    var body: some View {
        Button(action: action) {
            content
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityLabel(Text(verbatim: loc(tab.title)))
        .accessibilityAddTraits(isSelected ? AccessibilityTraits.isSelected : AccessibilityTraits())
    }

    private var content: some View {
        HStack(spacing: TideSpace.s) {
            Image(systemName: tab.systemImage)
                .font(Font.system(size: 18, weight: .semibold))
            if isSelected && showsLabel {
                Text(verbatim: loc(tab.title))
                    .font(Font.system(size: 14, weight: .semibold))
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        // Aqua never carries Foam/white: the selected content is Abyss.
        .foregroundStyle(isSelected ? TideBrand.abyss : inactiveColor)
        .padding(.horizontal, isSelected ? 18 : 0)
        .frame(minWidth: 60)
        .frame(height: TideTabBar.itemHeight)
        .background(capsule)
        .contentShape(Capsule())
    }

    private var capsule: some View {
        ZStack {
            if isSelected {
                Capsule()
                    .fill(TideBrand.aqua)
                    .matchedGeometryEffect(id: "tide.tab.capsule", in: namespace)
            }
        }
    }
}
