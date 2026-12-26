import SwiftUI

/// Visual placeholders only; provider authentication will be connected separately.
struct AuthProviderPlaceholder: View {
    enum Provider { case google, apple }
    let provider: Provider

    var body: some View {
        Button {} label: {
            Group {
                if provider == .apple {
                    Image(systemName: "apple.logo")
                        .font(.title2)
                } else {
                    Image("GoogleMark")
                        .renderingMode(.original)
                        .resizable()
                        .scaledToFit()
                        .frame(width: RevioDesign.Size.providerIcon, height: RevioDesign.Size.providerIcon)
                }
            }
            .foregroundStyle(RevioDesign.Colors.textPrimary)
            .frame(maxWidth: .infinity, minHeight: RevioDesign.Size.buttonMinHeight)
            .overlay(Capsule().strokeBorder(RevioDesign.Colors.border, lineWidth: RevioDesign.Border.standard))
            .contentShape(Capsule())
        }
        .buttonStyle(AuthProviderPlaceholderStyle())
        .disabled(true)
        .accessibilityLabel(provider == .apple ? "Sign in with Apple" : "Sign in with Google")
        .accessibilityHint("Coming soon")
    }
}

/// Preserve provider artwork colors while the placeholder remains disabled to interaction.
private struct AuthProviderPlaceholderStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
    }
}

struct AuthProviderOptions: View {
    var body: some View {
        VStack(spacing: RevioDesign.Spacing.small) {
            HStack(spacing: RevioDesign.Spacing.medium) {
                AuthProviderPlaceholder(provider: .google)
                AuthProviderPlaceholder(provider: .apple)
            }
            HStack(spacing: RevioDesign.Spacing.medium) {
                dividerLine
                Text("OR")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(RevioDesign.Colors.textSecondary)
                    .fixedSize()
                dividerLine
            }
        }
    }

    private var dividerLine: some View {
        Rectangle()
            .fill(RevioDesign.Colors.border)
            .frame(height: RevioDesign.Border.standard)
            .accessibilityHidden(true)
    }
}
