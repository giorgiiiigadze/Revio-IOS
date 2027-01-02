import SwiftUI

/// Shared between a countdown and the session loading behind it.
@Observable
final class SessionCountdown {
    /// Set by the session while its first exercise is loading.
    var isWaitingForSession = false
    fileprivate(set) var isCovering = true
}

/// Counts to three on top of its destination, which uses that time to load.
struct ExerciseCountdownView<Destination: View>: View {
    @ViewBuilder let start: () -> Destination

    @State private var countdown = SessionCountdown()

    var body: some View {
        ZStack {
            start()
                .environment(countdown)
                .allowsHitTesting(!countdown.isCovering)
                .accessibilityHidden(countdown.isCovering)

            if countdown.isCovering {
                CountdownNumbers(countdown: countdown)
                    .transition(.opacity)
            }
        }
    }
}

private struct CountdownNumbers: View {
    let countdown: SessionCountdown

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var numeralSize: CGFloat = 100
    @State private var count = 0

    var body: some View {
        ZStack {
            if count > 0 {
                Text(count, format: .number)
                    .font(.system(size: numeralSize, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .id(count)
                    .transition(reduceMotion ? .identity : .scale(scale: 0.8).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RevioDesign.Colors.exerciseSessionBackground.ignoresSafeArea())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Exercise starts in three seconds")
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar, .tabBar)
        .task {
            do {
                for second in 1...3 {
                    try Task.checkCancellation()
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) {
                        count = second
                    }
                    try await Task.sleep(for: .seconds(1))
                }
                // Stay on the last number for a slow server, but not so long that the close button is out of reach.
                let deadline = ContinuousClock.now + .seconds(5)
                while countdown.isWaitingForSession, ContinuousClock.now < deadline {
                    try await Task.sleep(for: .milliseconds(50))
                }
                try Task.checkCancellation()
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                    countdown.isCovering = false
                }
            } catch {
                // Leaving the countdown cancels the task.
            }
        }
    }
}

#if DEBUG
#Preview("Countdown — Fast and Slow Session") {
    @Previewable @State var isSlow = false
    @Previewable @State var run = 0

    ExerciseCountdownView { CountdownPreviewSession(delay: isSlow ? 5 : 1) }
        .id(run)
        .overlay(alignment: .bottom) {
            HStack {
                Button("Fast") { isSlow = false; run += 1 }
                Button("Slow") { isSlow = true; run += 1 }
            }
            .buttonStyle(.bordered)
            .tint(.primary)
        }
        .preferredColorScheme(.dark)
}

private struct CountdownPreviewSession: View {
    let delay: Double
    @Environment(SessionCountdown.self) private var countdown: SessionCountdown?
    @State private var isReady = false

    var body: some View {
        Text(isReady ? "First question" : "Loading")
            .onAppear { countdown?.isWaitingForSession = true }
            .task {
                try? await Task.sleep(for: .seconds(delay))
                isReady = true
                countdown?.isWaitingForSession = false
            }
    }
}
#endif
