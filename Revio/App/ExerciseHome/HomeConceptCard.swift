import SwiftUI

struct HomeConceptCard<Details: View, Review: View>: View {
    let concept: HomeConcept
    @ViewBuilder let details: () -> Details
    @ViewBuilder let review: () -> Review

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = concept.palette
        let totalCount = concept.exercises.count
        let completedCount = concept.completedCount
        let progress = totalCount > 0 ? Double(completedCount) / Double(totalCount) : 0

        VStack(spacing: 20) {
            NavigationLink(destination: details) {
                VStack(spacing: 20) {
                    ExerciseSubjectBadge(subject: concept.subjectTitle)
                        .foregroundStyle(.secondary)

                    illustration

                    VStack(spacing: 8) {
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

            VStack(spacing: 20) {
                ExerciseProgressTrack(progress: progress,
                                      fillColor: palette.base,
                                      barHeight: 8, showsEdge: false)
                    .accessibilityHidden(true)

                Text(progressMessage(completed: completedCount, total: totalCount))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("\(completedCount) of \(totalCount) completed")

                if concept.dueCount > 0 {
                    PracticeSessionButton("Start review", destination: review)
                        .accessibilityLabel("Start review for \(concept.title)")
                        .buttonStyle(RevioPrimaryButtonStyle(font: RevioDesign.Typography.conceptCardAction,
                                                            face: palette.base, edge: palette.dark,
                                                            foreground: .white, premium: true))
                } else {
                    NavigationLink("View exercises", destination: details)
                        .buttonStyle(actionStyle(palette))
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 20)
        .modifier(ExerciseCardBorder(cornerRadius: 28, lineWidth: 1))
    }

    private var illustration: some View {
        let color: Color = colorScheme == .light ? Color(white: 0.17) : .white

        return Group {
            if let illustrationName {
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

    private var illustrationName: String? {
        switch concept.illustrationKey {
        case "biology": "BiologyIllustration"
        case "computer_science": "MachineLearningIllustration"
        default: nil
        }
    }

    private var reviewMessage: LocalizedStringKey {
        let due = concept.dueCount
        if due == 0 {
            let messages: [LocalizedStringKey] = [
                "Intermission. Nothing due just yet.",
                "Your next recall is backstage.",
                "No reviews due. Cue the credits.",
                "Your exercises are on a coffee break.",
                "All quiet in the memory vault.",
                "The sequel is still in rehearsal.",
                "No encore just yet.",
                "Your next review is in the wings."
            ]
            let seed = concept.id.uuidString.utf8.reduce(0) { $0 + Int($1) }
            return messages[seed % messages.count]
        }
        if concept.completedCount == concept.exercises.count {
            return due == 1 ? "One exercise wants an encore." : "\(due) exercises want an encore."
        }
        return due == 1 ? "One exercise would like a word." : "\(due) exercises just called a meeting."
    }

    private func progressMessage(completed: Int, total: Int) -> LocalizedStringKey {
        if completed == 0 { return "Every story starts somewhere." }
        if completed == total { return "That’s a wrap!" }
        if completed * 2 == total { return "Halfway through the plot!" }
        if completed == total - 1 { return "One last plot twist." }
        if completed == 1 { return "And so it begins…" }
        return "The plot thickens…"
    }

    private var exerciseCount: LocalizedStringKey {
        let dueCount = concept.dueCount
        if dueCount > 0 {
            return dueCount == 1 ? "1 exercise due for review" : "\(dueCount) exercises due for review"
        }
        let count = concept.exercises.count
        return count == 1 ? "1 exercise" : "\(count) exercises"
    }

    private func actionStyle(_ palette: RevioBadgePalette) -> RevioPrimaryButtonStyle {
        return RevioPrimaryButtonStyle(font: RevioDesign.Typography.conceptCardAction,
                                       face: palette.base,
                                       edge: palette.dark,
                                       foreground: .white)
    }
}

#if DEBUG
#Preview("Concept Card — Review Due") {
    HomeConceptCardPreview(title: "Activation Functions")
        .preferredColorScheme(.dark)
}

#Preview("Concept Card — No Review Due") {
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
                } review: {
                    Text(concept.exercises.first(where: \.isAvailableNow)?.exercise.question ?? concept.title)
                }
                .padding(21)
            }
        }
        .background(RevioDesign.Colors.tabPageBackground)
    }
}
#endif
