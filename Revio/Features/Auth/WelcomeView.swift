import RiveRuntime
import SwiftUI

struct WelcomeView: View {
    @Environment(\.colorScheme) private var colorScheme

    let onContinue: () -> Void

    private var isDark: Bool { colorScheme == .dark }

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 18) {
                    AnimatedRevMascot()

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

struct AnimatedRevMascot: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var mascotAnimation: Rive?

    var body: some View {
        Group {
            if let mascotAnimation, !reduceMotion {
                RiveUIViewRepresentable(rive: mascotAnimation)
            } else {
                Image("RevMascot")
                    .resizable()
                    .scaledToFit()
            }
        }
        .frame(width: 92, height: 92)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: reduceMotion) {
            guard !reduceMotion, mascotAnimation == nil else { return }
            do {
                let worker = try await Worker()
                let file = try await File(source: .local("IdleRevAnimation", .main), worker: worker)
                let animation = try await Rive(file: file)
                try Task.checkCancellation()
                mascotAnimation = animation
            } catch {
                // The static mascot remains visible when playback is unavailable.
            }
        }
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
