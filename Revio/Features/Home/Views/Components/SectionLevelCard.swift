import SwiftUI

/// The selected level's progress and the button that starts its session.
/// Shares its shape and padding with ExerciseDetailsCard.
struct SectionLevelCard<Session: View>: View {
    let concept: HomeConcept
    let action: ConceptAction
    let palette: RevioBadgePalette
    @ViewBuilder let session: () -> Session

    var body: some View {
        VStack(spacing: RevioDesign.Spacing.medium) {
            VStack(spacing: RevioDesign.Spacing.xSmall) {
                Text(concept.title)
                    .rollingText(value: concept.title)
                    .font(.custom("Sansation-Bold", size: 22, relativeTo: .title3))
                    .lineLimit(2)
                    .accessibilityAddTraits(.isHeader)

                Text(message)
                    .rollingText(value: message)
                    .font(RevioDesign.Typography.conceptCardAction)
                    .foregroundStyle(.primary)
                    .accessibilityLabel(progressDescription)
            }
            .multilineTextAlignment(.center)

            PracticeSessionButton(actionTitle) {
                ExerciseCountdownView(start: session)
            }
            .buttonStyle(RevioPrimaryButtonStyle(
                font: RevioDesign.Typography.conceptCardAction,
                face: palette.base,
                edge: palette.dark,
                foreground: action == .review ? .black : .white,
                premium: action == .review,
                gradient: action == .review ? RevioDesign.Colors.premiumReviewPalette : nil
            ))
        }
        .padding(RevioDesign.Spacing.large)
        .frame(maxWidth: 600)
        .modifier(ExerciseCardBorder())
        .background(RevioDesign.Colors.tabPageBackground, in: RoundedRectangle(cornerRadius: ExerciseCardBorder.defaultCornerRadius))
    }

    private var actionTitle: LocalizedStringKey {
        switch action {
        case .resume: "Resume"
        case .review: "Review"
        case .start: concept.completedCount > 0 ? "Continue" : "Start"
        case .practiceAgain: "Practice again"
        }
    }

    /// What is left to do, or the reason to come back.
    private var message: LocalizedStringKey {
        let total = concept.exercises.count
        switch action {
        case let .resume(_, remaining):
            return remaining == 0 ? "Ready to finish!" : remainingMessage(remaining)
        case .review:
            return "Time to refresh this one"
        case .practiceAgain:
            return "That’s a wrap!"
        case .start:
            if concept.completedCount > 0 { return remainingMessage(total - concept.completedCount) }
            return total == 1 ? "Just 1 exercise!" : "\(total) exercises to explore"
        }
    }

    private func remainingMessage(_ count: Int) -> LocalizedStringKey {
        count == 1 ? "Just 1 more to go!" : "\(count) more to go!"
    }

    private var progressDescription: LocalizedStringKey {
        if case let .resume(_, remaining) = action {
            return remaining == 1 ? "1 exercise left" : "\(remaining) exercises left"
        }
        let total = concept.exercises.count
        return total == 1 ? "\(concept.completedCount) of 1 exercise done" : "\(concept.completedCount) of \(total) exercises done"
    }
}
