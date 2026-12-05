// OneWordAtATimeApp.swift — entry point. Owns the model and the router and hands them to RootView.
//
// Launch arguments (UI tests):
//   -uiTesting        isolated library directory and UserDefaults suite, unique per launch
//   -skipOnboarding   start on Discover instead of the welcome screen

import SwiftUI

@main
struct OneWordAtATimeApp: App {
    @State private var model: AppModel
    @State private var router: AppRouter

    @MainActor
    init() {
        let arguments: [String] = ProcessInfo.processInfo.arguments
        let launchModel: AppModel = AppLaunch.makeModel(arguments: arguments)
        self._model = State(initialValue: launchModel)
        self._router = State(initialValue: AppRouter())
    }

    var body: some Scene {
        WindowGroup {
            // RootView applies `.tideTheme(model.preferences.theme)` itself, inside a View body,
            // so a theme change is always observed.
            RootView()
                .environment(model)
                .environment(router)
                .environment(model.localization)
        }
    }
}

/// Launch-time configuration.
@MainActor
enum AppLaunch {
    static let uiTestingArgument: String = "-uiTesting"
    static let skipOnboardingArgument: String = "-skipOnboarding"

    /// True when the app was started by the UI tests.
    static var isUITesting: Bool {
        return ProcessInfo.processInfo.arguments.contains(uiTestingArgument)
    }

    static func makeModel(arguments: [String]) -> AppModel {
        let model: AppModel
        if arguments.contains(uiTestingArgument) {
            let token: String = UUID().uuidString
            let directory: URL = FileManager.default.temporaryDirectory
                .appendingPathComponent("uitest-" + token, isDirectory: true)
            let defaults: UserDefaults = UserDefaults(suiteName: "uitest-" + token) ?? UserDefaults.standard
            let library: LibraryStore = LibraryStore(directory: directory)
            let preferences: Preferences = Preferences(defaults: defaults)
            model = AppModel(library: library, preferences: preferences)
        } else {
            model = AppModel()
        }
        if arguments.contains(skipOnboardingArgument) {
            model.preferences.onboardingSeen = true
        }
        return model
    }
}
