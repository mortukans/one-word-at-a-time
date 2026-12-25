// ReaderScreen.swift — entry point of the immersive reader (S06). Presented in a fullScreenCover
// by RootView for `AppRouter.reader`.
//
//   ReaderScreen(request: request)
//
// This file only creates the `ReaderSession` (once, on appear), applies the reader theme and
// chooses between the live reader and the "nothing to read" state. The reader itself is
// `ReaderLiveView`.

import SwiftUI

struct ReaderScreen: View {
    private let request: ReaderRequest

    @Environment(AppModel.self) private var model
    @Environment(AppRouter.self) private var router

    @State private var session: ReaderSession?

    init(request: ReaderRequest) {
        self.request = request
    }

    var body: some View {
        ReaderStage(
            session: session,
            preferences: model.preferences,
            onClose: { close() }
        )
        .tideTheme(model.preferences.theme)
        .onAppear {
            createSessionIfNeeded()
        }
    }

    /// The session starts paused with its first group visible. The sink is held weakly by the
    /// session; `model.library` is owned by the app model.
    private func createSessionIfNeeded() {
        guard session == nil else { return }
        let preferences: Preferences = model.preferences
        session = ReaderSession(
            content: request.content,
            startIndex: request.startIndex,
            wpm: preferences.wpm,
            groupSize: preferences.groupSize,
            punctuationPauses: preferences.punctuationPauses,
            priorReadSeconds: request.priorReadSeconds,
            sink: model.library
        )
    }

    private func close() {
        router.closeReader()
    }
}

/// Inside the theme, so `\.tide` is the reader's palette.
private struct ReaderStage: View {
    let session: ReaderSession?
    let preferences: Preferences
    let onClose: () -> Void

    @Environment(\.tide) private var tide

    var body: some View {
        ZStack {
            tide.background
                .ignoresSafeArea()
            if let session: ReaderSession = session {
                if session.isEmpty {
                    ReaderEmptyView(onClose: onClose)
                } else {
                    ReaderLiveView(session: session, preferences: preferences, onClose: onClose)
                }
            }
        }
    }
}

/// Never a blank reader: content with no words gets a message and a way out.
private struct ReaderEmptyView: View {
    let onClose: () -> Void

    @Environment(Localization.self) private var loc

    var body: some View {
        EmptyStateView(
            lottie: nil,
            title: loc("Nothing to read here."),
            message: loc("This piece has no words. Go back and choose another."),
            buttonTitle: loc("Done"),
            action: onClose
        )
    }
}
