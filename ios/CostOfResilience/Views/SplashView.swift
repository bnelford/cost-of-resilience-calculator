import SwiftUI

/// Continues the system launch screen (see Info.plist), then fades into the app.
/// The mark must stay the same size and position as the launch image to avoid a jump.
struct SplashView: View {
    let onFinish: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsName = false
    @State private var isLeaving = false

    var body: some View {
        ZStack {
            Color("LaunchBackground")
            Image("SplashMark")
                .scaleEffect(isLeaving && !reduceMotion ? 1.15 : 1)
                .overlay(alignment: .bottom) {
                    Text("Cost of Resilience")
                        .font(.title2.weight(.semibold))
                        .fixedSize()
                        .offset(y: 48)
                        .opacity(showsName ? 1 : 0)
                }
        }
        .ignoresSafeArea()
        .opacity(isLeaving ? 0 : 1)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task {
            withAnimation(.easeOut(duration: 0.3)) { showsName = true }
            try? await Task.sleep(for: .milliseconds(900))
            withAnimation(.easeIn(duration: 0.3)) { isLeaving = true }
            try? await Task.sleep(for: .milliseconds(300))
            onFinish()
        }
    }
}
