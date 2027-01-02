import SwiftUI

struct OnboardingProgressHeader: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let progress: Double
    var fillDelay: Double = 0
    var onBack: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: RevioDesign.Spacing.small) {
            if let onBack {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 20, weight: .semibold))
                }
                .buttonStyle(RevioPlainButtonStyle())
                .accessibilityLabel("Back")
            }

            ExerciseProgressTrack(
                progress: progress,
                barHeight: 6,
                showsEdge: false
            )
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.3).delay(fillDelay), value: progress)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Onboarding progress")
            .accessibilityValue(Text(min(max(progress, 0), 1), format: .percent.precision(.fractionLength(0))))
        }
        .frame(maxWidth: RevioDesign.Size.contentMaxWidth)
        .padding(.horizontal, RevioDesign.Spacing.page)
        .frame(maxWidth: .infinity)
    }
}
