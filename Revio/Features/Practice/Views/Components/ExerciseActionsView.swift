import SwiftUI

struct ExerciseActionsView: View {
    let model: PracticeSessionModel
    let isFlashcard: Bool

    var body: some View {
        if model.pending {
            ProgressView("Your answer is being evaluated…")
            Button("Check evaluation") { Task { await model.recover() } }
            Button("Recover stalled evaluation") { Task { await model.submit(retryFailed: true) } }
            Text("The server will only restart an evaluation after its processing lease expires.").font(.footnote)
        } else if model.failed {
            Text("Evaluation could not finish. Your answer is saved and has not been marked incorrect.")
            Button("Retry saved evaluation") { Task { await model.submit(retryFailed: true) } }
            Button("Skip exercise") { Task { await model.skip() } }
        } else if model.needsRecovery {
            Text("Check the saved session before continuing.")
            Button("Recover session") { Task { await model.recover() } }
        } else if isFlashcard {
            if model.canRetrySubmission {
                Button("Retry saved answer") { Task { await model.submit() } }
                    .modifier(ExercisePrimaryActionStyle())
            }
            Button("Skip exercise") { Task { await model.skip() } }
                .disabled(model.inputLocked)
        } else {
            HStack(spacing: 6) {
                Button {
                    Task { await model.skip() }
                } label: {
                    Text("Skip").frame(minWidth: 46)
                }
                .buttonStyle(ExerciseSkipButtonStyle())
                .fixedSize(horizontal: true, vertical: false)
                .disabled(model.inputLocked)

                Button(model.canRetrySubmission ? "Retry saved answer" : "Check") {
                    Task { await model.submit() }
                }
                .modifier(ExercisePrimaryActionStyle(font: RevioDesign.Typography.authAction))
                .disabled(!model.canContinue && !model.canRetrySubmission)
            }
        }
    }
}

struct ExercisePrimaryActionStyle: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    var font: Font = .body.weight(.semibold)

    func body(content: Content) -> some View {
        let dark = colorScheme == .dark
        content.buttonStyle(RevioPrimaryButtonStyle(
            font: font,
            face: dark ? .white : Color(white: 28.0 / 255),
            edge: dark ? RevioDesign.Colors.actionEdge : .black,
            foreground: dark ? .black : .white,
            disabledFace: Color(white: dark ? 0.56 : 0.9),
            disabledForeground: Color(white: dark ? 0.24 : 0.42)
        ))
    }
}

private struct ExerciseSkipButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let depth = RevioDesign.Size.buttonDepth
        let pressed = isEnabled && configuration.isPressed
        let stroke = Color(white: 67.0 / 255).opacity(isEnabled ? 1 : 0.55)
        let shape = Capsule()

        configuration.label
            .font(RevioDesign.Typography.authAction)
            .foregroundStyle(RevioDesign.Colors.textPrimary.opacity(isEnabled ? 1 : 0.45))
            .padding(.horizontal, RevioDesign.Spacing.large)
            .padding(.vertical, RevioDesign.Spacing.small)
            .frame(minHeight: RevioDesign.Size.buttonMinHeight)
            .background(RevioDesign.Colors.exerciseSessionBackground, in: shape)
            .overlay {
                shape
                    .strokeBorder(stroke)
                    .allowsHitTesting(false)
            }
            .contentShape(shape)
            .offset(y: pressed ? depth : 0)
            .background {
                if isEnabled {
                    shape.fill(stroke).offset(y: depth)
                }
            }
            .padding(.bottom, depth)
    }
}
