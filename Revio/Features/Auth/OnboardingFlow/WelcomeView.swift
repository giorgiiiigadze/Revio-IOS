import RiveRuntime
import SwiftUI

struct WelcomeView: View {
    let onContinue: () -> Void

    var body: some View {
        ZStack(alignment: .bottom) {
            GeometryReader { geometry in
                let width = min(geometry.size.width, geometry.size.height * 0.55)

                ZStack(alignment: .bottom) {
                    Color(white: 28.0 / 255.0)

                    RevIntroductionAnimation(width: width)

                    Text("Hi there, I’m Rev!")
                        .font(.custom("Sansation-Bold", size: 20, relativeTo: .title3))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                        .accessibilityAddTraits(.isHeader)
                        .position(x: geometry.size.width / 2, y: geometry.size.height * 0.287)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
            }
            .ignoresSafeArea()

            Button("Continue", action: onContinue)
                .buttonStyle(RevioPrimaryButtonStyle(
                    font: RevioDesign.Typography.authAction,
                    face: .white,
                    foreground: .black
                ))
                .frame(maxWidth: RevioDesign.Size.contentMaxWidth)
                .padding(.horizontal, 20)
                .padding(.bottom, RevioDesign.Spacing.small)
        }
        .preferredColorScheme(.dark)
    }
}

private struct RevIntroductionAnimation: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(MascotLaunch.self) private var launch: MascotLaunch?
    @State private var animation: Rive?
    @State private var loadFailed = false

    let width: CGFloat

    var body: some View {
        let scale = width / 390
        ZStack {
            if reduceMotion || loadFailed {
                Image("RevIntroductionPose")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 647.65 * 1.04 * scale, height: 647.65 * 1.04 * scale)
                    .position(x: width / 2, y: 371 * scale)
            } else if let animation {
                RiveUIViewRepresentable(rive: animation)
                    .paused(launch?.isVisible == true)
            }
        }
        .frame(width: width, height: 500 * scale)
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: reduceMotion) {
            guard !reduceMotion else {
                animation = nil
                return
            }
            loadFailed = false
            do {
                let worker = try await Worker()
                let file = try await File(source: .local("RevIntroduction", .main), worker: worker)
                let animation = try await Rive(file: file)
                try Task.checkCancellation()
                self.animation = animation
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                loadFailed = true
            }
        }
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
