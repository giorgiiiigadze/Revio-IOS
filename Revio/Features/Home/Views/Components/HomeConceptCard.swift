import SwiftUI

struct HomeConceptCard<Details: View, Session: View>: View {
    let concept: HomeConcept
    @ViewBuilder let details: () -> Details
    @ViewBuilder let session: () -> Session

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = concept.palette
        let isDue = concept.dueCount > 0
        let totalCount = concept.exercises.count
        let completedCount = concept.completedCount
        let progress = totalCount > 0 ? Double(completedCount) / Double(totalCount) : 0

        VStack(spacing: RevioDesign.Spacing.xLarge) {
            NavigationLink(destination: details) {
                VStack(spacing: RevioDesign.Spacing.xLarge) {
                    if isDue {
                        dueBadge(color: palette.base)
                    } else if concept.isCompleted {
                        completedBadge(color: palette.text)
                    } else {
                        ExerciseSubjectBadge(subject: concept.subjectTitle)
                            .foregroundStyle(.secondary)
                    }

                    illustration

                    VStack(spacing: RevioDesign.Spacing.small) {
                        Text(concept.title)
                            .font(.custom("Sansation-Bold", size: 18, relativeTo: .title3))
                            .foregroundStyle(.primary)
                            .accessibilityAddTraits(.isHeader)
                    }
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .accessibilityElement(children: .combine)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the exercises for this concept")

            VStack(spacing: RevioDesign.Spacing.xLarge) {
                ConceptProgressBar(progress: progress, color: palette.base)
                    .accessibilityHidden(true)

                Text(isDue ? "Time to refresh this one"
                     : progressMessage(completed: completedCount, total: totalCount))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("\(completedCount) of \(totalCount) completed")

                PracticeSessionButton(buttonTitle) {
                    ExerciseCountdownView(start: session)
                }
                .buttonStyle(RevioPrimaryButtonStyle(font: RevioDesign.Typography.conceptCardAction,
                                                    face: palette.base, edge: palette.dark,
                                                    foreground: .white, premium: isDue))
            }
        }
        .padding(.horizontal, RevioDesign.Spacing.large)
        .padding(.vertical, RevioDesign.Spacing.xLarge)
        .modifier(ExerciseCardBorder(cornerRadius: RevioDesign.Radius.card, lineWidth: 1))
    }

    private var buttonTitle: LocalizedStringKey {
        if concept.dueCount > 0 { return "Review now" }
        return concept.isCompleted ? "Practice again" : "Practice Concept"
    }

    // Status badges take the subject badge's place; the section banner already names the subject.
    private func dueBadge(color: Color) -> some View {
        statusBadge("Due for review", systemImage: "clock.fill")
            .foregroundStyle(.white)
            .background(color, in: Capsule())
    }

    /// Outlined, so a due review stands out more.
    private func completedBadge(color: Color) -> some View {
        statusBadge("Completed", systemImage: "checkmark")
            .foregroundStyle(color)
            .overlay { Capsule().strokeBorder(color, lineWidth: 1) }
    }

    private func statusBadge(_ title: LocalizedStringKey, systemImage: String) -> some View {
        HStack(spacing: RevioDesign.Spacing.xSmall) {
            Image(systemName: systemImage)
                .accessibilityHidden(true)
            Text(title)
        }
        .font(.caption2.weight(.semibold))
        .padding(.horizontal, RevioDesign.Spacing.small)
        .padding(.vertical, RevioDesign.Spacing.xSmall)
    }

    private var illustration: some View {
        let color: Color = colorScheme == .light ? Color(white: 0.17) : .white

        return Group {
            if let illustrationName = concept.illustrationName {
                Image(illustrationName)
                    .resizable()
                    .scaledToFit()
            } else {
                Rectangle()
                    .fill(color)
            }
        }
        .frame(width: 180, height: 180)
        .accessibilityHidden(true)
    }

    private func progressMessage(completed: Int, total: Int) -> LocalizedStringKey {
        if completed == 0 { return "Every story starts somewhere." }
        if completed == total { return "That’s a wrap!" }
        if completed * 2 == total { return "Halfway through the plot!" }
        if completed == total - 1 { return "One last plot twist." }
        if completed == 1 { return "And so it begins…" }
        return "The plot thickens…"
    }
}

#if DEBUG
#Preview("Concept Card — Review Due") {
    HomeConceptCardPreview(title: "Activation Functions")
        .preferredColorScheme(.light)
}

#Preview("Concept Card — Completed") {
    HomeConceptCardPreview(title: "Pooling Layers")
        .preferredColorScheme(.light)
}

private struct HomeConceptCardPreview: View {
    let title: String

    var body: some View {
        let samples = homePreviewExercises
        let completed = Set(samples.filter { $0.conceptTitle == title }.prefix(1).map(\.id))
        let model = ExerciseHomeModel(samples: samples, completedExerciseIDs: completed)

        NavigationStack {
            if let concept = model.concepts.first(where: { $0.title == title }) {
                HomeConceptCard(concept: concept) {
                    Text(concept.title)
                } session: {
                    Text(concept.exercises.first(where: \.isAvailableNow)?.exercise.question ?? concept.title)
                }
                .padding(RevioDesign.Spacing.page)
            }
        }
        .background(RevioDesign.Colors.tabPageBackground)
    }
}
#endif
