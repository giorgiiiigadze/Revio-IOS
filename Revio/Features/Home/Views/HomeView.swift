import SwiftUI

struct HomeView: View {
    let model: ExerciseHomeModel
    let showLearn: () -> Void

    @State private var visibleConceptID: UUID?
    @State private var presentedSection: HomeConcept?

    init(model: ExerciseHomeModel, showLearn: @escaping () -> Void = {}) {
        self.model = model
        self.showLearn = showLearn
    }

    #if DEBUG
    fileprivate init(samples: [HomeExercise]) {
        let completed = Set(samples.prefix(1).map(\.id))
        let upcomingReviews = samples.filter { !$0.isAvailableNow }.enumerated().map { index, sample in
            let conceptID = sample.exercise.concept_id
            let label = RecallLabel(id: conceptID, title: sample.sourceTitle, illustration_key: sample.illustrationKey)
            return RecallState(id: conceptID, concept_id: conceptID, concept_title: sample.conceptTitle,
                               subject: label, topic: label, last_reviewed_at: nil,
                               next_review_at: Date.now.addingTimeInterval(Double(index + 1) * 86_400),
                               review_count: 1)
        }
        self.init(model: ExerciseHomeModel(samples: samples, completedExerciseIDs: completed,
                                           upcomingReviews: upcomingReviews))
    }
    #endif

    var body: some View {
        let blockingFailure = model.loaded ? nil : model.error
        Group {
            if let failure = blockingFailure {
                ServerUnavailableView(failure: failure, isRetrying: model.loading) {
                    Task { await model.refreshAll(restartCatalog: true) }
                }
            } else {
                homeContent
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
        .toolbarBackgroundVisibility(.hidden, for: .tabBar)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(blockingFailure == nil ? .visible : .hidden, for: .navigationBar)
        .toolbar(blockingFailure == nil ? .automatic : .hidden, for: .tabBar)
        .toolbar { ExerciseHomeHeader() }
        .fullScreenCover(item: $presentedSection) { concept in
            SectionPageView(title: concept.subjectTitle, palette: concept.palette)
        }
    }

    private var homeContent: some View {
        let concepts = model.concepts
        let visibleConcept = concepts.first { $0.id == visibleConceptID } ?? concepts.first
        let showsFirstRecallCard = model.loaded && model.error == nil && !model.hasScheduledRecalls
        return ScrollView {
            VStack(spacing: 16) {
                if model.loaded, model.error != nil {
                    HomeRefreshNotice(model: model)
                        .padding(.horizontal, 21)
                }
                if model.loaded && concepts.isEmpty {
                    NoConceptsView(systemImage: "rectangle.on.rectangle", addMaterial: showLearn)
                } else {
                    HomeConceptCarousel(concepts: concepts, visibleConceptID: $visibleConceptID, showsSkeleton: !model.loaded) { concept in
                        HomeConceptCard(concept: concept) {
                            ConceptExercisesView(model: model, concept: concept)
                        } session: {
                            if let auth = model.auth {
                                let launch: SessionLaunch = concept.dueCount > 0
                                    ? .recall(.concept(concept.id))
                                    : .practice(.concept(concept.id))
                                PracticeSessionView(auth: auth, launch: launch)
                            } else {
                                Text(concept.exercises.first(where: \.isAvailableNow)?.exercise.question ?? concept.title)
                                    .padding()
                            }
                        }
                    }
                }

                if showsFirstRecallCard || !model.upcomingReviews.isEmpty {
                    LazyVStack(spacing: 20) {
                        if showsFirstRecallCard {
                            ScheduleFirstRecallCard()
                        } else {
                            SectionDivider(title: "Coming Up")

                            ForEach(model.upcomingReviews) { review in
                                ReviewExerciseContainer(
                                    title: review.concept_title,
                                    subtitle: upcomingSubtitle(for: review.next_review_at),
                                    subtitleAboveTitle: true,
                                    isClickable: false
                                )
                            }
                        }
                    }
                    .padding(.horizontal, 21)
                    .padding(.top, 8)
                }
            }
            .frame(maxWidth: 600)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity)
        }
        .refreshable { await model.refreshAll(restartCatalog: true) }
        .safeAreaInset(edge: .top, spacing: 0) {
            if let visibleConcept {
                let precedingConcepts = concepts.prefix { $0.subjectKey != visibleConcept.subjectKey }
                let sectionNumber = Set(precedingConcepts.map(\.subjectKey)).count + 1

                HomeSectionContainer(
                    title: "Section \(sectionNumber), \(visibleConcept.subjectTitle)",
                    subtitle: "Refresh your knowledge",
                    palette: visibleConcept.palette
                ) {
                    presentedSection = visibleConcept
                }
                .accessibilityHint("Opens this section")
                .padding(.horizontal, 21)
                .frame(maxWidth: 600)
                .padding(.top, 16)
            }
        }
    }

    private func upcomingSubtitle(for date: Date) -> String {
        let calendar = Calendar.current
        let day: String
        if calendar.isDateInToday(date) {
            day = "Today"
        } else if calendar.isDateInTomorrow(date) {
            day = "Tomorrow"
        } else {
            day = date.formatted(date: .abbreviated, time: .omitted)
        }
        return "\(day) · \(date.formatted(date: .omitted, time: .shortened))"
    }
}

#if DEBUG
#Preview("Splash → Home") {
    @Previewable @State var launch = MascotLaunch()

    NavigationStack {
        HomeView(samples: homePreviewExercises)
    }
    .id(ObjectIdentifier(launch))
    .environment(launch)
    .overlay(alignment: .bottom) {
        if launch.isVisible {
            MascotSplashScreen(launch: launch, ready: true)
                .ignoresSafeArea()
        } else {
            Button("Replay splash") { launch = MascotLaunch() }
                .buttonStyle(.borderedProminent)
        }
    }
    .preferredColorScheme(.dark)
}

#Preview("Home — Standalone") {
    NavigationStack {
        HomeView(samples: homePreviewExercises)
    }
    .preferredColorScheme(.dark)
}

#Preview("Home — Dark") {
    TabView {
        NavigationStack { HomeView(samples: homePreviewExercises) }
            .tabItem { Label("Home", systemImage: "house") }
        Color.clear.tabItem { Label("Schedule", systemImage: "calendar") }
        Color.clear.tabItem { Label("Learn", systemImage: "pencil") }
        Color.clear.tabItem { Label("Library", systemImage: "books.vertical") }
    }
    .preferredColorScheme(.dark)
    .tint(.white)
}

#Preview("Home — First recall") {
    @Previewable @State var model = ExerciseHomeModel(samples: homePreviewExercises)

    TabView {
        NavigationStack { HomeView(model: model) }
            .tabItem { Label("Home", systemImage: "house") }
        Color.clear.tabItem { Label("Schedule", systemImage: "calendar") }
        Color.clear.tabItem { Label("Learn", systemImage: "pencil") }
        Color.clear.tabItem { Label("Library", systemImage: "books.vertical") }
    }
    .preferredColorScheme(.dark)
    .tint(.white)
}

#Preview("Home — Server unavailable") {
    @Previewable @State var model = ExerciseHomeModel(
        samples: [], loaded: false,
        failure: PageLoadFailure(APIError(status: 503, message: ""))
    )

    TabView {
        NavigationStack { HomeView(model: model) }
            .tabItem { Label("Home", systemImage: "house") }
        Color.clear.tabItem { Label("Schedule", systemImage: "calendar") }
        Color.clear.tabItem { Label("Learn", systemImage: "pencil") }
        Color.clear.tabItem { Label("Library", systemImage: "books.vertical") }
    }
    .preferredColorScheme(.dark)
    .tint(.white)
}

#Preview("Home — Loading concepts") {
    @Previewable @State var model = ExerciseHomeModel(samples: [], loaded: false)

    TabView {
        NavigationStack { HomeView(model: model) }
            .tabItem { Label("Home", systemImage: "house") }
        Color.clear.tabItem { Label("Schedule", systemImage: "calendar") }
        Color.clear.tabItem { Label("Learn", systemImage: "pencil") }
        Color.clear.tabItem { Label("Library", systemImage: "books.vertical") }
    }
    .preferredColorScheme(.dark)
    .tint(.white)
}
#endif

#if DEBUG
#Preview("Home — Light") {
    TabView {
        NavigationStack { HomeView(samples: homePreviewExercises) }
            .tabItem { Label("Home", systemImage: "house") }
        Color.clear.tabItem { Label("Schedule", systemImage: "calendar") }
        Color.clear.tabItem { Label("Learn", systemImage: "pencil") }
        Color.clear.tabItem { Label("Library", systemImage: "books.vertical") }
    }
    .preferredColorScheme(.light)
    .tint(.black)
}
#endif
