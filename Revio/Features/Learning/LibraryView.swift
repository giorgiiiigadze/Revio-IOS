import SwiftUI

struct LibraryView: View {
    let model: ExerciseHomeModel
    var browseSubjects: () -> Void = {}
    var showLearn: () -> Void = {}
    private let sectionHeaderSpacing: CGFloat = 24

    @State private var selectedSubject: String?
    @State private var selectedConcept: UUID?
    @State private var destination: ConceptDestination?

    private struct ConceptDestination: Hashable {
        let conceptID: UUID
        var exerciseID: UUID?
    }

    private struct SubjectGroup: Identifiable {
        let id: String
        let title: String
        let concepts: [HomeConcept]
    }

    private var subjectGroups: [SubjectGroup] {
        Dictionary(grouping: model.concepts, by: \.subjectKey).map { key, concepts in
            SubjectGroup(id: key, title: concepts[0].subjectTitle,
                         concepts: concepts.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending })
        }.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    var body: some View {
        let groups = subjectGroups
        let subjectID = groups.contains { $0.id == selectedSubject } ? selectedSubject : nil
        let availableGroups = groups.filter { subjectID == nil || $0.id == subjectID }
        let concepts = availableGroups.flatMap(\.concepts)
        let conceptID = concepts.contains { $0.id == selectedConcept } ? selectedConcept : nil
        let reviewDates = model.reviewDatesByConcept

        libraryContent(availableGroups: availableGroups, concepts: concepts,
                       conceptID: conceptID, reviewDates: reviewDates)
        .background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
        .overlay { bottomGradient }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { libraryHeader(groups: groups, concepts: concepts, subjectID: subjectID) }
        .toolbarBackgroundVisibility(.hidden, for: .tabBar)
        .refreshable { await model.refreshAll(restartCatalog: true) }
        .onChange(of: groups.map(\.id)) { _, ids in
            if let selectedSubject, !ids.contains(selectedSubject) { self.selectedSubject = nil }
        }
        .onChange(of: concepts.map(\.id)) { _, ids in
            if let selectedConcept, !ids.contains(selectedConcept) { self.selectedConcept = nil }
        }
        .navigationDestination(item: $destination) { destination in
            if let concept = model.concepts.first(where: { $0.id == destination.conceptID }) {
                ConceptExercisesView(model: model, concept: concept, initialExerciseID: destination.exerciseID)
            } else {
                ContentUnavailableView("Concept unavailable", systemImage: "rectangle.on.rectangle")
            }
        }
    }

    private func libraryContent(availableGroups: [SubjectGroup], concepts: [HomeConcept],
                                conceptID: UUID?, reviewDates: [UUID: Date]) -> some View {
        Group {
            if !model.loaded, let error = model.error {
                ServerUnavailableView(failure: error, isRetrying: model.loading) {
                    Task { await model.refreshAll(restartCatalog: true) }
                }
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        if model.loaded, model.error != nil {
                            HomeRefreshNotice(model: model)
                        }

                        if !model.loaded {
                            ProgressView("Loading concepts…")
                                .frame(maxWidth: .infinity, minHeight: 200)
                        } else if concepts.isEmpty {
                            ContentUnavailableView("No concepts yet", systemImage: "books.vertical",
                                                   description: Text("Generate exercises from your study material in Learn."))
                        } else {
                            if let exercise = model.recommendedExercise(
                                in: concepts.filter { conceptID == nil || $0.id == conceptID }
                            ) {
                                ReviewExerciseContainer(
                                    title: exercise.exercise.question,
                                    subtitle: exercise.subjectTitle ?? exercise.sourceTitle,
                                    subtitleAboveTitle: true,
                                    strokeStyle: .gradient,
                                    badge: "Recommended"
                                ) {
                                    destination = ConceptDestination(
                                        conceptID: exercise.exercise.concept_id,
                                        exerciseID: exercise.id
                                    )
                                }
                            }

                            conceptSections(groups: availableGroups, conceptID: conceptID, reviewDates: reviewDates)
                        }
                    }
                    .frame(maxWidth: 600)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    private func conceptSections(groups: [SubjectGroup], conceptID: UUID?, reviewDates: [UUID: Date]) -> some View {
        let firstVisibleGroupID = groups.first { group in
            group.concepts.contains { conceptID == nil || $0.id == conceptID }
        }?.id

        return ForEach(groups) { group in
            let concepts = group.concepts.filter { conceptID == nil || $0.id == conceptID }
            if !concepts.isEmpty {
                Section {
                    ForEach(concepts) { concept in
                        ReviewExerciseContainer(
                            title: concept.title,
                            subtitle: "Not scheduled",
                            subtitleAboveTitle: true,
                            reviewDate: reviewDates[concept.id]
                        ) {
                            destination = ConceptDestination(conceptID: concept.id)
                        }
                    }
                } header: {
                    if let concept = group.concepts.first {
                        LibrarySubjectHeader(
                            title: group.title,
                            illustrationName: concept.illustrationName
                        )
                        .padding(.top, group.id == firstVisibleGroupID ? 0 : sectionHeaderSpacing)
                    }
                }
            }
        }
    }

    private var bottomGradient: some View {
        let blue = Color("LaunchBlue")

        return Color.clear
            .overlay(alignment: .bottom) {
                LinearGradient(
                    colors: [blue.opacity(0), blue],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 200)
                .opacity(0.25)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func libraryHeader(groups: [SubjectGroup], concepts: [HomeConcept], subjectID: String?) -> some ToolbarContent {
        LibraryToolbar() {
            Menu {
                Picker("Subject filter", selection: $selectedSubject) {
                    Text("All subjects").tag(nil as String?)
                    ForEach(groups) { group in
                        Text(group.title).tag(Optional(group.id))
                    }
                }

                Picker("Concept filter", selection: $selectedConcept) {
                    Text("All concepts").tag(nil as UUID?)
                    ForEach(concepts) { concept in
                        Text(subjectID == nil ? "\(concept.title) · \(concept.subjectTitle)" : concept.title)
                            .tag(Optional(concept.id))
                    }
                }

                Divider()
                Button("Browse subjects", systemImage: "list.bullet.rectangle", action: browseSubjects)
                Button("Generate knowledge", systemImage: "pencil", action: showLearn)
            } label: {
                Label("Library options", systemImage: "ellipsis")
                    .labelStyle(.iconOnly)
            }
        }
    }

}

struct LibrarySubjectHeader: View {
    let title: String
    var description = "Small steps add up. Keep it going with every review."
    let illustrationName: String?

    private let illustrationSize: CGFloat = 100

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(RevioDesign.Typography.sectionTitle)
                    .accessibilityAddTraits(.isHeader)

                Text(description)
                    .font(RevioDesign.Typography.sectionDescription)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, minHeight: illustrationSize, alignment: .topLeading)

            illustration
        }
        .padding(.top, 12)
    }

    private var illustration: some View {
        Group {
            if let illustrationName {
                Image(illustrationName)
                    .resizable()
                    .scaledToFit()
            } else {
                Rectangle()
                    .fill(.white)
            }
        }
        .frame(width: illustrationSize, height: illustrationSize)
        .accessibilityHidden(true)
    }

}

private struct LibraryToolbar<Trailing: View>: ToolbarContent {
    @ViewBuilder let trailing: () -> Trailing

    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Image("RevMascot")
                .resizable()
                .scaledToFit()
                .frame(width: 38, height: 38)
                .accessibilityHidden(true)
        }
        .sharedBackgroundVisibility(.hidden)

        ToolbarItem(placement: .topBarTrailing) {
            trailing()
        }
    }
}

#if DEBUG
#Preview("Library Subject Header", traits: .sizeThatFitsLayout) {
    LibrarySubjectHeader(
        title: "Machine Learning",
        illustrationName: "MachineLearningIllustration"
    )
    .frame(width: 350)
    .padding(20)
    .background(RevioDesign.Colors.tabPageBackground)
    .preferredColorScheme(.dark)
}

private var libraryPreviewModel: ExerciseHomeModel {
    let overdueConceptID = homePreviewExercises.first?.exercise.concept_id
    let exercises = homePreviewExercises.map { sample in
        var item = sample
        item.subjectTitle = sample.sourceTitle == "Electric Circuits" ? "Physics" : "Machine Learning"
        item.isAvailableNow = sample.exercise.concept_id == overdueConceptID
        return item
    }
    let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: .now) ?? .now
    let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: .now) ?? .now
    let upcoming = exercises.map { item in
        let label = RecallLabel(id: item.exercise.concept_id, title: item.subjectTitle ?? item.sourceTitle, illustration_key: nil)
        let reviewDate = item.exercise.concept_id == overdueConceptID ? yesterday : tomorrow
        return RecallState(id: item.id, concept_id: item.exercise.concept_id, concept_title: item.conceptTitle,
                           subject: label, topic: label, last_reviewed_at: nil, next_review_at: reviewDate, review_count: 1)
    }
    return ExerciseHomeModel(samples: exercises, upcomingReviews: upcoming)
}

private struct LibraryPreview: View {
    var body: some View {
        TabView(selection: .constant(3)) {
            Color.clear.tabItem { Label("Home", systemImage: "house") }.tag(0)
            Color.clear.tabItem { Label("Schedule", systemImage: "calendar") }.tag(1)
            Color.clear.tabItem { Label("Learn", systemImage: "pencil") }.tag(2)
            NavigationStack { LibraryView(model: libraryPreviewModel) }
                .tabItem { Label("Library", systemImage: "books.vertical") }
                .tag(3)
        }
    }
}

#Preview("Library — Dark") {
    LibraryPreview()
        .preferredColorScheme(.dark)
        .tint(.white)
}

#Preview("Library — Light") {
    LibraryPreview()
        .preferredColorScheme(.light)
        .tint(.black)
}
#endif
