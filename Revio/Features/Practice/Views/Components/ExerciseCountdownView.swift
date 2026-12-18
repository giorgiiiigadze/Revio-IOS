import SwiftUI

struct ExerciseCountdownView<Destination: View>: View {
    @ViewBuilder let start: () -> Destination

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var numeralSize: CGFloat = 100
    @State private var count = 0

    var body: some View {
        if count > 3 {
            start()
        } else {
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
            .background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Exercise starts in three seconds")
            .overlay(alignment: .topLeading) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(RevioDesign.Colors.textSecondary)
                        .frame(width: RevioDesign.Size.controlMinHeight, alignment: .leading)
                }
                .buttonStyle(RevioPlainButtonStyle())
                .accessibilityLabel("Cancel countdown")
                .padding(.horizontal)
                .padding(.vertical, 4)
            }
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
                    try Task.checkCancellation()
                    count = 4
                } catch {
                    // Leaving the countdown cancels the task before a session starts.
                }
            }
        }
    }
}
