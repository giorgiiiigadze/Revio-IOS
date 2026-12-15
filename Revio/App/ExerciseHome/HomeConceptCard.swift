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
                            .font(.custom("Sansation-Bold", size: 20, relativeTo: .title3))
                            .foregroundStyle(.primary)
                            .accessibilityAddTraits(.isHeader)

                        Text(exerciseCount)
                            .font(.body)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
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

            VStack(spacing: 12) {
                ExerciseProgressTrack(progress: progress,
                                      fillColor: palette.base,
                                      barHeight: 10, showsEdge: false)
                    .accessibilityHidden(true)

                Text("\(completedCount) of \(totalCount) completed")
                    .font(.body)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)

                if concept.dueCount > 0 {
                    NavigationLink("Start review", destination: review)
                        .accessibilityLabel("Start review for \(concept.title)")
                        .buttonStyle(RevioPrimaryButtonStyle(font: RevioDesign.Typography.authAction,
                                                            foreground: .black, premium: true))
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
            if concept.subjectTitle.caseInsensitiveCompare("Machine Learning") == .orderedSame {
                Image("MachineLearningIllustration")
                    .resizable()
                    .scaledToFit()
            } else {
                Rectangle()
                    .fill(color)
            }
        }
        .frame(width: 168, height: 152)
        .accessibilityHidden(true)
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
        let foreground = palette == .lime ? Color(red: 38.0 / 255, green: 51.0 / 255, blue: 0) : .white
        return RevioPrimaryButtonStyle(font: RevioDesign.Typography.authAction,
                                       face: palette.base,
                                       edge: palette.dark,
                                       foreground: foreground)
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
