import SwiftUI

struct PageLoadFailure: Equatable {
    let title: String
    let message: String

    init(_ error: Error) {
        if let api = error as? APIError, api.status >= 500 {
            title = "Server unavailable"
            message = "We’re having trouble connecting to Revio. Please try again in a moment."
        } else if let url = error as? URLError {
            switch url.code {
            case .notConnectedToInternet, .networkConnectionLost:
                title = "Connection interrupted"
                message = "Check your internet connection and try again."
            default:
                title = "Server unavailable"
                message = "We couldn’t connect to Revio. Please try again in a moment."
            }
        } else {
            title = "Something went wrong"
            message = learningError(error)
        }
    }
}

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
                .padding(RevioDesign.Spacing.large)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button(isRetrying ? "Trying again…" : "Try again", action: retry)
                .buttonStyle(RevioPrimaryButtonStyle(
                    font: RevioDesign.Typography.authAction,
                    face: colorScheme == .dark ? .white : Color(white: 0.12),
                    edge: colorScheme == .dark ? RevioDesign.Colors.actionEdge : .black,
                    foreground: colorScheme == .dark ? .black : .white
                ))
                .disabled(isRetrying)
                .frame(maxWidth: RevioDesign.Size.contentMaxWidth)
                .padding(.horizontal, RevioDesign.Spacing.large)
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
