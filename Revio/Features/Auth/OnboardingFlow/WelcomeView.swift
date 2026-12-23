import RiveRuntime
import SwiftUI

struct WelcomeView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var isCompact: Bool
    @State private var isTransitioning = false

    let onContinue: () -> Void

    private let darkBackground = Color(white: 28.0 / 255.0)
    private let compactMascotSize: CGFloat = 90

    var body: some View {
        ZStack(alignment: .bottom) {
            GeometryReader { geometry in
                let width = max(1, min(geometry.size.width, geometry.size.height * 0.55))
                let scale = width / 390
                let largeMascotSize = RevIntroductionAnimation.mascotSize * scale
                let compactCenterY = geometry.size.height * 0.465
                let mascotCenterY = isCompact ? compactCenterY : geometry.size.height - 129 * scale
                let mascotScale = isCompact ? compactMascotSize / largeMascotSize : 1
                let centerX = geometry.size.width / 2

                ZStack {
                    darkBackground
                    Color.white.opacity(isCompact ? 1 : 0)

                    RevIntroductionAnimation(scale: scale, isCompact: isCompact)
                        .scaleEffect(mascotScale)
                        .position(x: centerX, y: mascotCenterY)

                    Text("Hi there, I’m Rev!")
                        .font(.custom("Sansation-Bold", size: 24, relativeTo: .title3))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                        .accessibilityAddTraits(.isHeader)
                        .position(x: centerX, y: geometry.size.height * 0.287)
                        .opacity(isCompact ? 0 : 1)
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: isCompact)
                        .accessibilityHidden(isCompact)

                    Text("Great to meet you!\nI’ll be your learning companion.")
                        .font(.custom("Sansation-Bold", size: 20, relativeTo: .title3))
                        .foregroundStyle(.black)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, compactCenterY + compactMascotSize / 2 + 20)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .offset(y: isCompact ? 0 : 8)
                        .opacity(isCompact ? 1 : 0)
                        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25).delay(0.34), value: isCompact)
                        .accessibilityHidden(!isCompact)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
            }
            .ignoresSafeArea()

            Button("Continue", action: continueTapped)
                .buttonStyle(RevioPrimaryButtonStyle(
                    font: RevioDesign.Typography.authAction,
                    face: isCompact ? darkBackground : .white,
                    edge: isCompact ? Color(white: 157.0 / 255.0) : RevioDesign.Colors.actionEdge,
                    foreground: isCompact ? .white : .black
                ))
                .frame(maxWidth: RevioDesign.Size.contentMaxWidth)
                .padding(.horizontal, 20)
                .padding(.bottom, RevioDesign.Spacing.small)
        }
        .preferredColorScheme(isCompact ? .light : .dark)
    }

    private func continueTapped() {
        guard !isTransitioning else { return }

        if isCompact {
            onContinue()
        } else if reduceMotion {
            isCompact = true
        } else {
            isTransitioning = true
            withAnimation(.timingCurve(0.32, 0, 0.22, 1, duration: 0.62), completionCriteria: .removed) {
                isCompact = true
            } completion: {
                isTransitioning = false
            }
        }
    }
}

private struct RevIntroductionAnimation: View {
    // RevIntroductionFull uses the original animation on a 760-point square
    // artboard, with the resting mascot centered so it can scale without clipping.
    static let artboardSize: CGFloat = 760
    static let mascotSize: CGFloat = 647.65 * 1.04

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(MascotLaunch.self) private var launch: MascotLaunch?
    @State private var animation: Rive?
    @State private var viewModel: ViewModelInstance?

    private let eyeY = NumberProperty(path: "eyeY")

    let scale: CGFloat
    let isCompact: Bool

    var body: some View {
        ZStack {
            if let animation, !reduceMotion {
                RiveUIViewRepresentable(rive: animation)
                    .paused(launch?.isVisible == true)
            } else {
                StaticIntroductionMascot(size: Self.mascotSize * scale, isCompact: isCompact)
            }
        }
        .frame(width: Self.artboardSize * scale, height: Self.artboardSize * scale)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: reduceMotion || isCompact) {
            guard !reduceMotion else {
                animation = nil
                viewModel = nil
                return
            }
            guard !isCompact, animation == nil else { return }

            do {
                let worker = try await Worker()
                let file = try await File(source: .local("RevIntroductionFull", .main), worker: worker)
                let artboard = try await file.createArtboard()
                let viewModel = try await file.createViewModelInstance(.name("Default", from: .name("RevIntroduction")))
                let stateMachine = try await artboard.createStateMachine(binding: viewModel)
                let animation = try await Rive(file: file, artboard: artboard, stateMachine: stateMachine)
                try Task.checkCancellation()
                self.viewModel = viewModel
                self.animation = animation
            } catch {
                // The static pose remains visible when playback is unavailable.
            }
        }
        .task(id: isCompact) {
            guard isCompact, let viewModel else { return }

            // Move the original Rive eye shapes down as the mascot shrinks.
            let start = ContinuousClock.now
            let duration = 0.5
            while !Task.isCancelled {
                let elapsed = start.duration(to: .now).components
                let seconds = Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18
                let progress = min(seconds / duration, 1)
                let eased = progress * progress * (3 - 2 * progress)
                viewModel.setValue(of: eyeY, to: -73 + Float(eased) * 119.32)
                if progress >= 1 { break }
                try? await Task.sleep(for: .milliseconds(8))
            }
        }
    }
}

private struct StaticIntroductionMascot: View {
    let size: CGFloat
    let isCompact: Bool

    var body: some View {
        let scale = size / 647.65

        ZStack {
            Image("RevMascotBody")
                .resizable()
                .scaledToFit()

            HStack(spacing: 66.73 * scale) {
                Capsule()
                Capsule()
            }
            .foregroundStyle(Color(red: 1, green: 252.0 / 255, blue: 244.0 / 255))
            .frame(width: 214.85 * scale, height: 147.79 * scale)
            .position(x: size / 2, y: (isCompact ? 370.145 : 250.825) * scale)
        }
        .frame(width: size, height: size)
    }
}

#Preview("Welcome — Dark") {
    @Previewable @State var isCompact = false
    WelcomeView(isCompact: $isCompact, onContinue: {})
}

#Preview("Compact Introduction") {
    WelcomeView(isCompact: .constant(true), onContinue: {})
}
