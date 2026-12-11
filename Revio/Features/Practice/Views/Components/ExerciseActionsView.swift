import SwiftUI

struct ExerciseActionsView: View {
    let model: PracticeSessionModel
    let isFlashcard: Bool
    var usesMultipleChoiceLayout = false

    var body: some View {
        if model.pending {
            ProgressView("Your answer is being evaluated…")
            Button("Check evaluation") { Task { await model.recover() } }
            Button("Recover stalled evaluation") { Task { await model.submit(retryFailed: true) } }
            Text("The server will only restart an evaluation after its processing lease expires.").font(.footnote)
        } else if model.failed {
            Text("Evaluation could not finish. Your answer is saved and has not been marked incorrect.")
            Button("Retry saved evaluation") { Task { await model.submit(retryFailed: true) } }
        } else if model.needsRecovery {
            Text("Check the saved session before continuing.")
            Button("Recover session") { Task { await model.recover() } }
        } else if usesMultipleChoiceLayout {
            HStack(spacing: 6) {
                Button {
                    Task { await model.skip() }
                } label: {
                    Text("Skip").frame(minWidth: 54)
                }
                    .buttonStyle(ExerciseSkipButtonStyle())
                    .fixedSize(horizontal: true, vertical: false)
                    .disabled(model.inputLocked)

                Button(model.canRetrySubmission ? "Retry saved answer" : "Check") {
                    Task { await model.submit() }
                }
                .buttonStyle(RevioPrimaryButtonStyle(font: RevioDesign.Typography.authAction))
                .disabled(!model.canContinue && !model.canRetrySubmission)
            }
        } else {
            if model.canRetrySubmission {
                Button("Retry saved answer") { Task { await model.submit() } }.buttonStyle(RevioPrimaryButtonStyle())
            } else if !isFlashcard {
                Button("Check answer") { Task { await model.submit() } }
                    .buttonStyle(RevioPrimaryButtonStyle()).disabled(!model.canContinue)
            }
            Button("Skip exercise") { Task { await model.skip() } }
                .disabled(model.inputLocked)
        }
    }
}

private struct ExerciseSkipButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let depth = RevioDesign.Size.buttonDepth
        let pressed = isEnabled && configuration.isPressed
        let stroke = Color(white: isEnabled ? 0.70 : 0.30)
        let shape = Capsule()

        configuration.label
            .font(RevioDesign.Typography.authAction)
            .foregroundStyle(.white.opacity(isEnabled ? 1 : 0.45))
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
