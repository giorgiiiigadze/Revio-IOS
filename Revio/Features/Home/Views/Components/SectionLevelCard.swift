import SwiftUI

/// The selected level's progress and the button that starts its session.
/// Shares its shape and padding with ExerciseDetailsCard.
struct SectionLevelCard<Session: View>: View {
    let concept: HomeConcept
    let action: ConceptAction
    let palette: RevioBadgePalette
    @ViewBuilder let session: () -> Session

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 6) {
                Text(concept.title)
                    .rollingText(value: concept.title)
                    .font(RevioDesign.Typography.pageTitle)
                    .lineLimit(2)
                    .accessibilityAddTraits(.isHeader)

                Text(message)
                    .rollingText(value: message)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)

            PracticeSessionButton(actionTitle) {
                ExerciseCountdownView(start: session)
            }
            .buttonStyle(RevioPrimaryButtonStyle(
                font: RevioDesign.Typography.conceptCardAction,
                face: palette.base,
                edge: palette.dark,
                foreground: .white,
                premium: action == .review
            ))
        }
        .padding(14)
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

    private var message: LocalizedStringKey {
        if case let .resume(_, remaining) = action {
            return remaining == 0 ? "Ready to finish" : remaining == 1 ? "1 exercise left" : "\(remaining) exercises left"
        }
        let total = concept.exercises.count
        return total == 1 ? "\(concept.completedCount) of 1 exercise done" : "\(concept.completedCount) of \(total) exercises done"
    }
}
