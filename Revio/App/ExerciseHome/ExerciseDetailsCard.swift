import SwiftUI

struct ExerciseDetailsCard<Destination: View>: View {

    let exercise: HomeExercise
    @ViewBuilder let start: () -> Destination

    @ScaledMetric(relativeTo: .body)
    private var stepIconSize: CGFloat = 36

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {

            // MARK: - Header

            ExerciseSubjectBadge(subject: exercise.sourceTitle)
                .padding(.top, 8)

            // MARK: - Question

            Text(exercise.exercise.question)
                .font(RevioDesign.Typography.authAction)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            // MARK: - Exercise Steps

            VStack(alignment: .leading, spacing: 10) {
                step(exercise.firstStep.title)

                step(
                    exercise.exercise.content == .flashcard
                        ? "Rate your recall"
                        : "Review feedback"
                )
            }

            // MARK: - Start Button

            NavigationLink(destination: start) {
                Text("Start Exercise")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(
                RevioPrimaryButtonStyle(
                    font: RevioDesign.Typography.authAction,
                    face: HomePalette.coral,
                    edge: HomePalette.edge,
                    foreground: .white
                )
            )
        }
        .padding(.horizontal, 14)
        .padding(.top, 14)
        .padding(.bottom, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 42)
                .strokeBorder(
                    HomePalette.border,
                    lineWidth: 2
                )
        }
    }

    // MARK: - Step Component

    private func step(_ title: String) -> some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 10)
                .fill(HomePalette.surface)
                .frame(
                    width: stepIconSize,
                    height: stepIconSize
                )
                .accessibilityHidden(true)

            Text(title)
                .font(RevioDesign.Typography.authAction)
        }
    }
}

// MARK: - Colors

private enum HomePalette {
    static let surface = Color(white: 0.17)

    static let coral = Color(
        red: 1,
        green: 0.36,
        blue: 0.33
    )

    static let edge = Color(
        red: 0.88,
        green: 0.16,
        blue: 0.12
    )

    static let border = Color(
        red: 179.0 / 255,
        green: 179.0 / 255,
        blue: 179.0 / 255
    )
    .opacity(0.6)
}

// MARK: - Preview

#if DEBUG
#Preview("Exercise Details") {
    NavigationStack {
        if let sample = homePreviewExercises.first {
            ExerciseDetailsCard(exercise: sample) {
                Text(sample.exercise.question)
                    .padding()
            }
            .padding(.horizontal, 21)
            .foregroundStyle(.white)
            .frame(
                maxWidth: .infinity,
                maxHeight: .infinity
            )
            .background(
                RevioDesign.Colors.tabPageBackground
                    .ignoresSafeArea()
            )
        }
    }
    .preferredColorScheme(.dark)
}
#endif
