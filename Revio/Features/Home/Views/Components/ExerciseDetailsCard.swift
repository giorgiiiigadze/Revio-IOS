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
        VStack(alignment: .leading, spacing: usesCompactSpacing ? RevioDesign.Spacing.small : RevioDesign.Spacing.medium) {

            // MARK: - Header

            ExerciseSubjectBadge(subject: exercise.sourceTitle)
                .padding(.top, usesCompactSpacing ? RevioDesign.Spacing.xSmall : RevioDesign.Spacing.small)

            // MARK: - Question

            Text(exercise.exercise.question)
                .font(RevioDesign.Typography.authAction)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            // MARK: - Exercise Steps

            VStack(alignment: .leading, spacing: RevioDesign.Spacing.small) {
                step(exercise.firstStepTitle)

                step(
                    exercise.exercise.content == .flashcard
                        ? "Rate your recall"
                        : "Review feedback"
                )
            }

            // MARK: - Start Button

            PracticeSessionButton(actionTitle, rollsTitle: false, destination: start)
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
        .padding(.horizontal, RevioDesign.Spacing.large)
        .padding(.vertical, usesCompactSpacing ? RevioDesign.Spacing.medium : RevioDesign.Spacing.large)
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

        return HStack(spacing: RevioDesign.Spacing.medium) {
            RoundedRectangle(cornerRadius: RevioDesign.Radius.medium)
                .fill(HomePalette.surface)
                .frame(width: badgeSize, height: badgeSize)
                .accessibilityHidden(true)

            Text(title)
                .font(RevioDesign.Typography.authAction)
        }
    }
}

struct ExerciseCardBorder: ViewModifier {
    static let defaultCornerRadius = RevioDesign.Radius.cover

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
                savedSession: CoverSessionProgress(sessionID: UUID(), remainingExercises: 2, lastActivityAt: nil)
            ) {
                Text(sample.exercise.question)
            }
            .padding(.horizontal, RevioDesign.Spacing.page)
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
            .padding(.horizontal, RevioDesign.Spacing.page)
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
