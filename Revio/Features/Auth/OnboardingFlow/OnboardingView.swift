import SwiftUI

struct OnboardingView: View {
    @Environment(\.colorScheme) private var colorScheme

    let onContinue: () -> Void

    var body: some View {
        Text("This is onboarding")
            .font(RevioDesign.Typography.authTitle)
            .multilineTextAlignment(.center)
            .accessibilityAddTraits(.isHeader)
            .padding(RevioDesign.Spacing.large)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Button("Continue", action: onContinue)
                    .buttonStyle(RevioPrimaryButtonStyle(
                        font: RevioDesign.Typography.authAction,
                        face: colorScheme == .light ? Color(white: 28.0 / 255.0) : RevioDesign.Colors.action,
                        edge: colorScheme == .light ? Color(white: 157.0 / 255.0) : RevioDesign.Colors.actionEdge,
                        foreground: colorScheme == .light ? .white : RevioDesign.Colors.onAction
                    ))
                    .frame(maxWidth: RevioDesign.Size.contentMaxWidth)
                    .padding(.horizontal, 20)
                    .padding(.bottom, RevioDesign.Spacing.small)
                    .frame(maxWidth: .infinity)
            }
            .background(RevioDesign.Colors.background.ignoresSafeArea())
    }
}

#Preview("Onboarding — Light") {
    OnboardingView(onContinue: {})
        .preferredColorScheme(.light)
}

#Preview("Onboarding — Dark") {
    OnboardingView(onContinue: {})
        .preferredColorScheme(.dark)
}
