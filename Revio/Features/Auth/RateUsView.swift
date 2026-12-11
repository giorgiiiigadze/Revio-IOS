import SwiftUI

struct RateUsView: View {
    @Environment(\.colorScheme) private var colorScheme

    let onRate: () -> Void
    let onNotNow: () -> Void

    private var isDark: Bool { colorScheme == .dark }
    private var background: Color { isDark ? Color(white: 20.0 / 255.0) : .white }

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 0) {
                    Spacer(minLength: RevioDesign.Spacing.section)
                    artwork
                    Spacer(minLength: RevioDesign.Spacing.section)
                    greeting
                    Spacer(minLength: RevioDesign.Spacing.section)
                }
                .frame(maxWidth: RevioDesign.Size.contentMaxWidth)
                .padding(.horizontal, RevioDesign.Spacing.large)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            actions
                .padding(.horizontal, 20)
                .padding(.bottom, RevioDesign.Spacing.small)
                .background(background)
        }
        .background(background.ignoresSafeArea())
    }

    private var artwork: some View {
        VStack(spacing: RevioDesign.Spacing.section) {
            Image("RevMascot")
                .resizable()
                .scaledToFit()
                .frame(width: 92, height: 92)

            HStack(spacing: 6) {
                ForEach(0..<5) { _ in
                    Image(systemName: "star.fill")
                }
            }
            .font(.system(size: 30, weight: .semibold))
            .foregroundStyle(.linearGradient(
                colors: [Color("AmberLight"), Color("AmberStrong")],
                startPoint: .top,
                endPoint: .bottom
            ))
        }
        .accessibilityHidden(true)
    }

    private var greeting: some View {
        VStack(spacing: RevioDesign.Spacing.medium) {
            Text("Enjoying Revio?")
                .font(RevioDesign.Typography.authTitle)
                .accessibilityAddTraits(.isHeader)

            Text("Take a moment to rate us!")
                .font(RevioDesign.Typography.authPrompt)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
    }

    private var actions: some View {
        VStack(spacing: RevioDesign.Spacing.small) {
            Button(action: onRate) {
                Text("Rate us")
                    .font(RevioDesign.Typography.authAction)
                    .padding(.vertical, RevioDesign.Spacing.small)
                    .frame(maxWidth: .infinity, minHeight: RevioDesign.Size.buttonMinHeight)
                    .overlay {
                        Capsule()
                            .strokeBorder(.primary.opacity(0.25), lineWidth: 2)
                            .allowsHitTesting(false)
                    }
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)

            Button("Not now", action: onNotNow)
                .buttonStyle(RevioPrimaryButtonStyle(
                    font: RevioDesign.Typography.authAction,
                    face: isDark ? .white : Color(white: 20.0 / 255.0),
                    foreground: isDark ? .black : .white
                ))
        }
        .frame(maxWidth: RevioDesign.Size.contentMaxWidth)
        .frame(maxWidth: .infinity)
    }
}

#Preview("Rate Us — Dark") {
    RateUsView(onRate: {}, onNotNow: {})
        .preferredColorScheme(.dark)
}

#Preview("Rate Us — Light") {
    RateUsView(onRate: {}, onNotNow: {})
        .preferredColorScheme(.light)
}
