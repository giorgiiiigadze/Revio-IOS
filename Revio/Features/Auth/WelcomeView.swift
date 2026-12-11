import SwiftUI

struct WelcomeView: View {
    @Environment(\.colorScheme) private var colorScheme

    let onContinue: () -> Void

    private var isDark: Bool { colorScheme == .dark }

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 18) {
                    Image("RevMascot")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 92, height: 92)
                        .accessibilityHidden(true)

                    Text("Hi, I’m Rev!\nGreat to meet you.")
                        .font(.custom("Sansation-Bold", size: 20, relativeTo: .title3))
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                }
                .frame(maxWidth: RevioDesign.Size.contentMaxWidth)
                .padding(RevioDesign.Spacing.large)
                .padding(.top, 40)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button("Continue", action: onContinue)
                .buttonStyle(RevioPrimaryButtonStyle(
                    font: RevioDesign.Typography.authAction,
                    face: isDark ? .white : RevioDesign.Colors.exerciseSessionBackground,
                    foreground: isDark ? .black : .white
                ))
                .frame(maxWidth: RevioDesign.Size.contentMaxWidth)
                .padding(.horizontal, 20)
                .frame(maxWidth: .infinity)
        }
        .background((isDark ? Color(white: 20.0 / 255.0) : Color.white).ignoresSafeArea())
    }
}

#Preview("Welcome — Dark") {
    WelcomeView(onContinue: {})
        .preferredColorScheme(.dark)
}

#Preview("Welcome — Light") {
    WelcomeView(onContinue: {})
        .preferredColorScheme(.light)
}
