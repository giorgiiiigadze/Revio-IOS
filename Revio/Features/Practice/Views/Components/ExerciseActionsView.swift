import SwiftUI

struct ExerciseActionsView: View {
    let model: PracticeSessionModel
    let isFlashcard: Bool

    @Environment(\.colorScheme) private var colorScheme
    @State private var isTakingLong = false

    var body: some View {
        VStack(alignment: .leading, spacing: RevioDesign.Spacing.small) {
            actions
        }
        .task(id: model.pending) {
            isTakingLong = false
            guard model.pending else { return }
            try? await Task.sleep(for: .seconds(20))
            if !Task.isCancelled { isTakingLong = true }
        }
    }

    @ViewBuilder private var actions: some View {
        if model.pending && isTakingLong {
            Text("This is taking longer than usual. Your answer is saved.")
            Button("Check again") { Task { await model.recover() } }
            Button("Restart the check") { Task { await model.submit(retryFailed: true) } }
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
            if !model.isSingleExercise {
                Button("Skip exercise") { Task { await model.skip() } }
                    .disabled(model.inputLocked)
            }
        } else {
            HStack(spacing: RevioDesign.Spacing.small) {
                // A single exercise has nothing to skip to.
                if !model.isSingleExercise {
                    Button {
                        Task { await model.skip() }
                    } label: {
                        BusyLabel(title: "Skip", isBusy: model.isSkipping).frame(minWidth: 46)
                    }
                    .buttonStyle(ExerciseSkipButtonStyle())
                    .fixedSize(horizontal: true, vertical: false)
                    .disabled(model.pending || (model.inputLocked && !model.isLoading))
                }

                Button {
                    Task { await model.submit() }
                } label: {
                    BusyLabel(title: model.canRetrySubmission ? "Retry saved answer" : "Check",
                              isBusy: model.isChecking,
                              busyDescription: "Checking your answer",
                              tint: colorScheme == .dark ? .black : .white)
                }
                .modifier(ExercisePrimaryActionStyle(font: RevioDesign.Typography.authAction))
                .disabled(!model.hasAnswer && !model.canRetrySubmission)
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
            .padding(.horizontal, RevioDesign.Spacing.xxLarge)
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
