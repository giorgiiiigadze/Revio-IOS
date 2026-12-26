import RiveRuntime
import SwiftUI

struct WelcomeView: View {
    enum Stage: Equatable {
        case welcome, introduction, question(Int)

        var questionIndex: Int? {
            if case let .question(index) = self { return index }
            return nil
        }
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isTransitioning = false
    @State private var answerReactions = 0

    @Binding var stage: Stage
    let question: OnboardingQuestion
    @Binding var selectedAnswerID: String?
    let progress: Double
    let onContinue: () -> Void

    private var isCompact: Bool { stage != .welcome }
    private var isPersonalizing: Bool { stage.questionIndex != nil }

    private let buttonFace = Color(white: 28.0 / 255.0)
    private let compactMascotSize: CGFloat = 90

    var body: some View {
        VStack(spacing: 0) {
            OnboardingPersonalizationView(
                isVisible: isPersonalizing,
                question: question,
                selectedAnswerID: $selectedAnswerID,
                progress: progress,
                onBack: backTapped
            )

            Button("Continue", action: continueTapped)
                .buttonStyle(RevioPrimaryButtonStyle(
                    font: RevioDesign.Typography.authAction,
                    face: buttonFace,
                    edge: Color(white: 157.0 / 255.0),
                    foreground: .white
                ))
                .disabled(isPersonalizing && selectedAnswerID == nil)
                .frame(maxWidth: RevioDesign.Size.contentMaxWidth)
                .padding(.horizontal, 20)
                .padding(.bottom, RevioDesign.Spacing.small)
        }
        .backgroundPreferenceValue(RevLandingPoint.self) { landing in
            scene(landing: landing)
        }
        .onChange(of: AnswerSelection(questionID: question.id, answerID: selectedAnswerID)) { old, new in
            // Moving between questions also changes the selection; only react to a pick.
            guard old.questionID == new.questionID, new.answerID != nil,
                  isPersonalizing, !isTransitioning, !reduceMotion else { return }
            answerReactions += 1
        }
        .preferredColorScheme(.light)
    }

    private func continueTapped() {
        guard !isTransitioning else { return }
        switch stage {
        case .welcome: transition(to: .introduction)
        case .introduction: transition(to: .question(0))
        case .question: onContinue()
        }
    }

    private func backTapped() {
        if let index = stage.questionIndex, index > 0 {
            stage = .question(index - 1)
        } else {
            transition(to: .introduction)
        }
    }

    private func transition(to destination: Stage) {
        guard !isTransitioning else { return }
        guard !reduceMotion else {
            stage = destination
            return
        }

        let motion: Animation = stage == .welcome
            ? .timingCurve(0.32, 0, 0.22, 1, duration: 0.62)
            : .spring(duration: 0.54, bounce: 0.16).delay(destination.questionIndex != nil ? 0.1 : 0)

        isTransitioning = true
        withAnimation(motion, completionCriteria: .removed) {
            stage = destination
        } completion: {
            isTransitioning = false
        }
    }

    private var introductionTextMotion: Animation {
        stage == .introduction ? .easeInOut(duration: 0.25).delay(0.34) : .easeOut(duration: 0.16)
    }

    private func scene(landing: Anchor<CGPoint>?) -> some View {
        GeometryReader { geometry in
            let width = max(1, min(geometry.size.width, geometry.size.height * 0.55))
            let scale = width / 390
            let largeMascotSize = RevIntroductionAnimation.mascotSize * scale
            let compactCenterY = geometry.size.height * 0.465
            let target = landing.map { geometry[$0] } ?? CGPoint(x: geometry.size.width / 2, y: compactCenterY)
            let diameter = isPersonalizing ? 48 : compactMascotSize
            let size = isCompact ? diameter : largeMascotSize
            let initialY = isCompact ? compactCenterY : geometry.size.height - 129 * scale
            let centerX = geometry.size.width / 2

            ZStack {
                Color.white

                RevIntroductionAnimation(scale: scale, isCompact: isCompact)
                    .scaleEffect(size / largeMascotSize)
                    .frame(width: size, height: size)
                    .modifier(RevAnswerReaction(trigger: answerReactions, isActive: isPersonalizing && !reduceMotion, size: size))
                    .modifier(RevTakeoff(isActive: isPersonalizing && !reduceMotion))
                    .position(
                        x: isPersonalizing ? target.x : centerX,
                        y: isPersonalizing ? target.y : initialY
                    )

                Text("Hi, I’m Rev. Glad you’re here.")
                    .font(.custom("Sansation-Bold", size: 24, relativeTo: .title3))
                    .foregroundStyle(.black)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20)
                    .accessibilityAddTraits(.isHeader)
                    .position(x: centerX, y: geometry.size.height * 0.287)
                    .opacity(isCompact ? 0 : 1)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: isCompact)
                    .accessibilityHidden(isCompact)

                Text("Let’s find a way to study that fits you.")
                    .font(.custom("Sansation-Bold", size: 20, relativeTo: .title3))
                    .foregroundStyle(.black)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, compactCenterY + compactMascotSize / 2 + 20)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .offset(y: stage == .introduction ? 0 : 8)
                    .opacity(stage == .introduction ? 1 : 0)
                    .animation(reduceMotion ? nil : introductionTextMotion, value: stage)
                    .accessibilityHidden(stage != .introduction)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
        }
        .ignoresSafeArea()
    }
}

private struct AnswerSelection: Equatable {
    let questionID: String
    let answerID: String?
}

// Rev glances toward the answers, blinks, then hops once. The live eyes are
// covered by matching SwiftUI eyes while the reaction plays.
private struct RevAnswerReaction: ViewModifier {
    let trigger: Int
    let isActive: Bool
    let size: CGFloat

    nonisolated private struct Pose {
        var eyeCover: CGFloat = 0
        var look: CGFloat = 0
        var eyeOpen: CGFloat = 1
        var squash: CGFloat = 0
        var lift: CGFloat = 0
    }

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: Pose(), trigger: trigger) { mascot, animatedPose in
            let pose = isActive ? animatedPose : Pose()
            mascot
                .overlay {
                    if pose.eyeCover > 0.5 {
                        eyes(pose)
                    }
                }
                .scaleEffect(x: 1 + 0.08 * pose.squash, y: 1 - 0.12 * pose.squash, anchor: .bottom)
                .offset(y: -pose.lift)
        } keyframes: { _ in
            KeyframeTrack(\.eyeCover) {
                MoveKeyframe(1)
                LinearKeyframe(1, duration: 0.92)
                MoveKeyframe(0)
            }
            KeyframeTrack(\.look) {
                CubicKeyframe(1, duration: 0.14)
                LinearKeyframe(1, duration: 0.3)
                CubicKeyframe(0, duration: 0.16)
            }
            KeyframeTrack(\.eyeOpen) {
                LinearKeyframe(1, duration: 0.26)
                CubicKeyframe(0.1, duration: 0.07)
                CubicKeyframe(1, duration: 0.1)
            }
            KeyframeTrack(\.squash) {
                LinearKeyframe(0, duration: 0.4)
                CubicKeyframe(1, duration: 0.09)
                CubicKeyframe(-0.5, duration: 0.1)
                CubicKeyframe(0, duration: 0.13)
                CubicKeyframe(0.6, duration: 0.08)
                CubicKeyframe(0, duration: 0.12)
            }
            KeyframeTrack(\.lift) {
                LinearKeyframe(0, duration: 0.48)
                CubicKeyframe(9, duration: 0.12)
                CubicKeyframe(0, duration: 0.12)
            }
        }
    }

    nonisolated private func eyes(_ pose: Pose) -> some View {
        // Same artwork units as StaticIntroductionMascot's compact pose.
        let unit = size / 647.65

        return ZStack {
            Color("LaunchBlue")
                .frame(width: 290 * unit, height: 230 * unit)

            HStack(spacing: 66.73 * unit) {
                Capsule()
                Capsule()
            }
            .foregroundStyle(Color(red: 1, green: 252.0 / 255, blue: 244.0 / 255))
            .frame(width: 214.85 * unit, height: 147.79 * unit)
            .scaleEffect(y: pose.eyeOpen)
            .offset(x: 34 * unit * pose.look, y: 40 * unit * pose.look)
        }
        .offset(y: 46.32 * unit)
    }
}

// The Rive file exposes eye position only. Close two blue lids over the
// compact pose during the brief dip, then uncover the live eyes again.
private struct RevTakeoff: ViewModifier {
    let isActive: Bool

    private struct Pose {
        var dip: CGFloat = 0
        var lift: CGFloat = 0
    }

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: Pose(), trigger: isActive) { mascot, pose in
            let dip = isActive ? pose.dip : 0
            mascot
                .overlay {
                    if dip > 0 {
                        VStack(spacing: 0) {
                            Color("LaunchBlue").scaleEffect(y: dip, anchor: .top)
                            Color("LaunchBlue").scaleEffect(y: dip, anchor: .bottom)
                        }
                        .frame(width: 36, height: 24)
                        .offset(y: 6)
                    }
                }
                .scaleEffect(x: 1 + 0.06 * dip, y: 1 - 0.12 * dip)
                .offset(y: isActive ? 5 * dip - pose.lift : 0)
        } keyframes: { _ in
            KeyframeTrack(\.dip) {
                CubicKeyframe(1, duration: 0.09)
                CubicKeyframe(0, duration: 0.11)
            }
            KeyframeTrack(\.lift) {
                LinearKeyframe(0, duration: 0.1)
                CubicKeyframe(22, duration: 0.15)
                CubicKeyframe(0, duration: 0.31)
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

#Preview("Welcome — Light") {
    @Previewable @State var stage = WelcomeView.Stage.welcome
    WelcomeView(
        stage: $stage,
        question: OnboardingQuestion.placeholders[0],
        selectedAnswerID: .constant(nil),
        progress: 0.07,
        onContinue: {}
    )
}

#Preview("Compact Introduction") {
    WelcomeView(
        stage: .constant(.introduction),
        question: OnboardingQuestion.placeholders[0],
        selectedAnswerID: .constant(nil),
        progress: 0.07,
        onContinue: {}
    )
}
