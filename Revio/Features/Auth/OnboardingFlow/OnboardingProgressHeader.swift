import SwiftUI

struct OnboardingProgressHeader: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let progress: Double
    var fillDelay: Double = 0
    var onBack: (() -> Void)? = nil

    private var isDark: Bool { colorScheme == .dark }
    private let accent = Color(red: 0, green: 57.0 / 255, blue: 1)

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
                fillColor: isDark ? RevioDesign.Colors.brandEdge : accent,
                fillEdgeColor: isDark ? accent : RevioDesign.Colors.brandEdge,
                barHeight: 6,
                showsEdge: false
            )
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.3).delay(fillDelay), value: progress)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Onboarding progress")
            .accessibilityValue(Text(min(max(progress, 0), 1), format: .percent.precision(.fractionLength(0))))
        }
        .frame(maxWidth: RevioDesign.Size.contentMaxWidth)
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity)
    }
}
