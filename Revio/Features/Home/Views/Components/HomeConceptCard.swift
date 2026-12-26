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

        VStack(spacing: 20) {
            NavigationLink(destination: details) {
                VStack(spacing: 20) {
                    if isDue {
                        dueBadge(color: palette.base)
                    } else {
                        ExerciseSubjectBadge(subject: concept.subjectTitle)
                            .foregroundStyle(.secondary)
                    }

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

                Text(isDue ? "Time to refresh this one"
                     : progressMessage(completed: completedCount, total: totalCount))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("\(completedCount) of \(totalCount) completed")

                PracticeSessionButton(isDue ? "Review now" : "Practice Concept") {
                    ExerciseCountdownView(start: session)
                }
                .buttonStyle(RevioPrimaryButtonStyle(font: RevioDesign.Typography.conceptCardAction,
                                                    face: palette.base, edge: palette.dark,
                                                    foreground: .white, premium: isDue))
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 20)
        .modifier(ExerciseCardBorder(cornerRadius: 28, lineWidth: 1))
    }

    /// Takes the subject badge's place; the section banner already names the subject.
    private func dueBadge(color: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "clock.fill")
                .accessibilityHidden(true)
            Text("Due for review")
        }
        .font(.caption2.weight(.semibold))
        .foregroundStyle(.white)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color, in: Capsule())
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

#Preview("Concept Card — No Review Due") {
    HomeConceptCardPreview(title: "Pooling Layers")
        .preferredColorScheme(.dark)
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
                .padding(21)
            }
        }
        .background(RevioDesign.Colors.tabPageBackground)
    }
}
#endif
