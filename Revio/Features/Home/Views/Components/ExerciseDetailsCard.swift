import SwiftUI

struct ExerciseDetailsCard<Destination: View>: View {

    let exercise: HomeExercise
    let palette: RevioBadgePalette
    /// Set while a session that includes this exercise is unfinished.
    var savedSession: CoverSessionProgress?
    var usesCompactSpacing = false
    @ViewBuilder let start: () -> Destination

    @ScaledMetric(relativeTo: .body)
    private var stepBadgeSize: CGFloat = 36

    var body: some View {
        VStack(alignment: .leading, spacing: usesCompactSpacing ? 10 : 14) {

            // MARK: - Header

            ExerciseSubjectBadge(subject: exercise.sourceTitle)
                .padding(.top, usesCompactSpacing ? 4 : 8)

            // MARK: - Question

            Text(exercise.exercise.question)
                .font(RevioDesign.Typography.authAction)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            // MARK: - Exercise Steps

            if let savedSession {
                Text(savedSession.remainingLabel)
                    .font(RevioDesign.Typography.sectionDescription)
                    .foregroundStyle(RevioDesign.Colors.textSecondary)
            } else {
                VStack(alignment: .leading, spacing: usesCompactSpacing ? 8 : 10) {
                    step(exercise.firstStepTitle)

                    step(
                        exercise.exercise.content == .flashcard
                            ? "Rate your recall"
                            : "Review feedback"
                    )
                }
            }

            // MARK: - Start Button

            PracticeSessionButton(actionTitle, destination: start)
            .buttonStyle(
                RevioPrimaryButtonStyle(
                    font: RevioDesign.Typography.conceptCardAction,
                    face: palette.base,
                    edge: palette.dark,
                    foreground: .white,
                    premium: showsDueReviewAction
                )
            )
        }
        .padding(.horizontal, 14)
        .padding(.vertical, usesCompactSpacing ? 12 : 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(ExerciseCardBorder())
    }

    private var actionTitle: LocalizedStringKey {
        if savedSession != nil { return "Continue" }
        return showsDueReviewAction ? "Due for review" : "Start Exercise"
    }

    private var showsDueReviewAction: Bool {
        exercise.isAvailableNow && savedSession == nil
    }

    // MARK: - Step Component

    private func step(_ title: String) -> some View {
        let badgeSize = usesCompactSpacing ? stepBadgeSize * 5 / 6 : stepBadgeSize

        return HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 10)
                .fill(HomePalette.surface)
                .frame(width: badgeSize, height: badgeSize)
                .accessibilityHidden(true)

            Text(title)
                .font(RevioDesign.Typography.authAction)
        }
    }
}

struct ExerciseCardBorder: ViewModifier {
    static let defaultCornerRadius: CGFloat = 42

    var cornerRadius = Self.defaultCornerRadius
    var lineWidth: CGFloat = 2

    func body(content: Content) -> some View {
        content.background {
            RoundedRectangle(cornerRadius: cornerRadius)
                .strokeBorder(HomePalette.border, lineWidth: lineWidth)
        }
    }
}

// MARK: - Colors

private enum HomePalette {
    static let surface = Color("HomeStepSurface")

    static let border = Color(
        red: 179.0 / 255,
        green: 179.0 / 255,
        blue: 179.0 / 255
    )
    .opacity(0.6)
}

// MARK: - Preview

#if DEBUG
#Preview("Exercise Details — Continue") {
    NavigationStack {
        if let sample = homePreviewExercises.first {
            ExerciseDetailsCard(
                exercise: sample, palette: .blue,
                savedSession: CoverSessionProgress(sessionID: UUID(), totalExercises: 7, remainingExercises: 2, lastActivityAt: nil)
            ) {
                Text(sample.exercise.question)
            }
            .padding(.horizontal, 21)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
        }
    }
    .preferredColorScheme(.dark)
}

#Preview("Exercise Details") {
    NavigationStack {
        if let sample = homePreviewExercises.first {
            ExerciseDetailsCard(exercise: sample, palette: .blue) {
                Text(sample.exercise.question)
                    .padding()
            }
            .padding(.horizontal, 21)
            .foregroundStyle(.primary)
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
