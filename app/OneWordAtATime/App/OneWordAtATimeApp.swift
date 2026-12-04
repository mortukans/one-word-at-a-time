import SwiftUI
import Lottie

@main
struct OneWordAtATimeApp: App {
    var body: some Scene {
        WindowGroup {
            BootstrapView()
        }
    }
}

/// Gate 0 placeholder: proves the toolchain (XcodeGen + SwiftUI + Lottie + bundled resources).
struct BootstrapView: View {
    var body: some View {
        ZStack {
            Color(red: 0x85 / 255, green: 0xCE / 255, blue: 0xD1 / 255).ignoresSafeArea()
            VStack(spacing: 16) {
                LottieView(animation: .named("splash_drop")).playing(loopMode: .playOnce)
                    .frame(width: 200, height: 200)
                Text("One Word at a Time").font(.system(size: 28, design: .serif))
            }
        }
    }
}
