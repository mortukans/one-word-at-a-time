// RootView.swift — welcome on first launch, otherwise the three-tab shell with the floating
// tab bar. The reader is presented above everything as a full-screen cover.

import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(AppRouter.self) private var router

    init() {}

    var body: some View {
        RootContent(router: router, onboardingSeen: model.preferences.onboardingSeen)
            .tideTheme(model.preferences.theme)
    }
}

private struct RootContent: View {
    let router: AppRouter
    let onboardingSeen: Bool

    var body: some View {
        Group {
            if onboardingSeen {
                RootTabShell(router: router)
            } else {
                WelcomeScreen()
            }
        }
    }
}

// MARK: - Tab shell

struct RootTabShell: View {
    @Bindable var router: AppRouter

    @Environment(AppModel.self) private var model

    init(router: AppRouter) {
        self._router = Bindable(wrappedValue: router)
    }

    /// Extra bottom inset for scroll content so that nothing rests behind the floating bar:
    /// the bar's reach from the physical bottom edge plus breathing room, minus what the system
    /// safe area (home indicator, keyboard) already provides.
    static func contentInset(safeBottom: CGFloat) -> CGFloat {
        let reserve: CGFloat = TideLayout.tabBarBottomInset + TideLayout.tabBarHeight + TideSpace.m
        return max(reserve - max(safeBottom, 0), 0)
    }

    private var isEditorOnTop: Bool {
        let path: [Route]
        switch router.tab {
        case .discover: path = router.discoverPath
        case .library: path = router.libraryPath
        case .settings: path = router.settingsPath
        }
        if let last: Route = path.last, case Route.editor = last { return true }
        return false
    }

    var body: some View {
        GeometryReader { (proxy: GeometryProxy) in
            RootTabs(
                router: router,
                bottomInset: RootTabShell.contentInset(safeBottom: proxy.safeAreaInsets.bottom)
            )
        }
        .overlay {
            // The editor owns the bottom edge (Save buttons): no tab bar over it.
            if !isEditorOnTop {
                RootTabBarHost(selection: $router.tab)
            }
        }
        .fullScreenCover(item: $router.reader) { (request: ReaderRequest) in
            RootReaderCover(request: request, model: model, router: router)
        }
    }
}

private struct RootTabs: View {
    @Bindable var router: AppRouter
    let bottomInset: CGFloat

    var body: some View {
        TabView(selection: $router.tab) {
            RootTabStack(path: $router.discoverPath, bottomInset: bottomInset) {
                DiscoverScreen()
            }
            .tag(AppTab.discover)

            RootTabStack(path: $router.libraryPath, bottomInset: bottomInset) {
                LibraryScreen()
            }
            .tag(AppTab.library)

            RootTabStack(path: $router.settingsPath, bottomInset: bottomInset) {
                SettingsScreen()
            }
            .tag(AppTab.settings)
        }
    }
}

/// One tab: a NavigationStack bound to the router's path, with the single Route mapping.
private struct RootTabStack<Root: View>: View {
    @Binding var path: [Route]
    let bottomInset: CGFloat
    let root: Root

    init(path: Binding<[Route]>, bottomInset: CGFloat, @ViewBuilder root: () -> Root) {
        self._path = path
        self.bottomInset = bottomInset
        self.root = root()
    }

    var body: some View {
        NavigationStack(path: $path) {
            root
                .toolbar(.hidden, for: .tabBar)
                .navigationDestination(for: Route.self) { (route: Route) in
                    RootDestination(route: route)
                        .toolbar(.hidden, for: .tabBar)
                }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Color.clear
                .frame(height: bottomInset)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .toolbar(.hidden, for: .tabBar)
    }
}

/// The one place that maps a Route to a screen.
struct RootDestination: View {
    let route: Route

    init(route: Route) {
        self.route = route
    }

    var body: some View {
        switch route {
        case .category(let categoryID):
            CategoryScreen(categoryID: categoryID)
        case .item(let itemID):
            ContentDetailScreen(itemID: itemID)
        case .editor(let textID):
            TextEditorScreen(textID: textID)
        case .howItWorks:
            HowItWorksScreen()
        }
    }
}

/// Pins the floating pill 34 pt above the physical bottom edge on every device. It ignores the
/// keyboard too, so the bar stays where it is (behind the keyboard) while the user types.
private struct RootTabBarHost: View {
    @Binding var selection: AppTab

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            TideTabBar(selection: $selection)
                .padding(.bottom, TideLayout.tabBarBottomInset)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea(.all, edges: .bottom)
    }
}

/// The reader, with the environment re-injected for the cover's own presentation context.
private struct RootReaderCover: View {
    let request: ReaderRequest
    let model: AppModel
    let router: AppRouter

    var body: some View {
        ReaderScreen(request: request)
            .environment(model)
            .environment(router)
            .environment(model.localization)
            .tideTheme(model.preferences.theme)
    }
}
