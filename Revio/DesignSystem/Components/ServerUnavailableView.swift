import SwiftUI

struct ServerUnavailableView: View {
    let failure: PageLoadFailure
    var isRetrying = false
    let retry: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: RevioDesign.Spacing.section) {
                    // Replace this placeholder with the server error illustration when available.
                    Rectangle()
                        .fill(.white)
                        .aspectRatio(1, contentMode: .fit)
                        .frame(maxWidth: 240)
                        .overlay {
                            Rectangle().strokeBorder(.primary.opacity(0.12))
                        }
                        .accessibilityHidden(true)

                    VStack(spacing: RevioDesign.Spacing.medium) {
                        Text(failure.title)
                            .font(RevioDesign.Typography.authTitle)
                            .accessibilityAddTraits(.isHeader)

                        Text(failure.message)
                            .font(RevioDesign.Typography.authPrompt)
                            .foregroundStyle(RevioDesign.Colors.textSecondary)
                    }
                    .multilineTextAlignment(.center)
                }
                .frame(maxWidth: RevioDesign.Size.contentMaxWidth)
                .padding(RevioDesign.Spacing.xxLarge)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button(action: retry) {
                Text(isRetrying ? "Trying again…" : "Try again")
                    .rollingText(value: isRetrying)
            }
                .buttonStyle(RevioPrimaryButtonStyle(
                    font: RevioDesign.Typography.authAction,
                    face: colorScheme == .dark ? .white : Color(white: 0.12),
                    edge: colorScheme == .dark ? RevioDesign.Colors.actionEdge : .black,
                    foreground: colorScheme == .dark ? .black : .white
                ))
                .disabled(isRetrying)
                .frame(maxWidth: RevioDesign.Size.contentMaxWidth)
                .padding(.horizontal, RevioDesign.Spacing.xxLarge)
                .padding(.vertical, RevioDesign.Spacing.medium)
                .frame(maxWidth: .infinity)
                .background(RevioDesign.Colors.tabPageBackground)
        }
        .background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
    }
}

#Preview("Server unavailable — Dark") {
    ServerUnavailableView(failure: PageLoadFailure(APIError(status: 503, message: "")), retry: {})
        .preferredColorScheme(.dark)
}

#Preview("Server unavailable — Light") {
    ServerUnavailableView(failure: PageLoadFailure(APIError(status: 503, message: "")), retry: {})
        .preferredColorScheme(.light)
}
