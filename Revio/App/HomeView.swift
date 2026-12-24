import SwiftUI

struct HomeView: View {
    let model: ExerciseHomeModel

    @State private var visibleConceptID: UUID?
    @State private var presentedSection: HomeConcept?
    @State private var upcomingPeriod: FilterPeriod = .week

    init(model: ExerciseHomeModel) {
        self.model = model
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
        let showsFirstRecallCard = model.loaded && model.error == nil && model.upcomingReviews.isEmpty
        return ScrollView {
            VStack(spacing: 16) {
                if model.loaded, model.error != nil {
                    HomeRefreshNotice(model: model)
                        .padding(.horizontal, 21)
                }
                if model.loaded && concepts.isEmpty {
                    ContentUnavailableView("No concepts yet", systemImage: "rectangle.on.rectangle",
                                           description: Text("Generate exercises from your study material in Learn."))
                } else {
                    HomeConceptCarousel(concepts: concepts, visibleConceptID: $visibleConceptID, showsSkeleton: !model.loaded) { concept in
                        HomeConceptCard(concept: concept) {
                            ConceptExercisesView(model: model, concept: concept)
                        } review: {
                            if let auth = model.auth {
                                PracticeSessionView(auth: auth, launch: .recall(.concept(concept.id)))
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

                            FilterContaienr(options: FilterPeriod.allCases, selection: $upcomingPeriod) {
                                $0.title
                            }
                            .accessibilityLabel("Upcoming review period")

                            let reviews = filteredUpcomingReviews
                            if reviews.isEmpty {
                                Text("No reviews in this period.")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            } else {
                                ForEach(reviews) { review in
                                    ReviewExerciseContainer(
                                        title: review.concept_title,
                                        subtitle: upcomingSubtitle(for: review.next_review_at),
                                        subtitleAboveTitle: true,
                                        isClickable: false
                                    )
                                }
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

    private var filteredUpcomingReviews: [RecallState] {
        let now = Date.now
        guard let end = Calendar.current.date(byAdding: upcomingPeriod.calendarComponent, value: 1, to: now) else {
            return model.upcomingReviews
        }
        return model.upcomingReviews.filter { $0.next_review_at >= now && $0.next_review_at < end }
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

struct ConceptExercisesView: View {
    let model: ExerciseHomeModel
    let concept: HomeConcept

    @State private var selectedID: UUID?
    @State private var usesCompactLayout = false

    init(model: ExerciseHomeModel, concept: HomeConcept, initialExerciseID: UUID? = nil) {
        self.model = model
        self.concept = concept
        _selectedID = State(initialValue: initialExerciseID)
    }

    var body: some View {
        let catalog = model.exercises.filter { $0.exercise.concept_id == concept.id }
        let resumableProgress = model.sessionProgress
        let resumable = catalog.filter { resumableProgress[$0.id] != nil }
        let due = catalog.filter { $0.isAvailableNow && resumableProgress[$0.id] == nil }
        let other = catalog.filter { !$0.isAvailableNow && resumableProgress[$0.id] == nil }
        let exercises = resumable + due + other
        let auth = model.auth
        let error = model.loaded ? nil : model.error
        let selectedExercise = exercises.first { $0.id == selectedID } ?? exercises.first
        let palette = concept.palette
        let savedSession = selectedExercise.flatMap { resumableProgress[$0.id] }
        let resumesSession = savedSession != nil
        let carouselSpacing: CGFloat = usesCompactLayout ? 8 : 16

        Group {
            if let error {
                ServerUnavailableView(failure: error, isRetrying: model.loading) {
                    Task { await model.refreshAll(restartCatalog: true) }
                }
            } else {
                VStack(spacing: carouselSpacing) {
                    if model.loaded, model.error != nil {
                        HomeRefreshNotice(model: model)
                            .padding(.horizontal, 21)
                    }

                    VStack(spacing: 16) {
                        if !exercises.isEmpty || !model.loaded {
                            ExerciseCoverCarousel(
                                exercises: exercises,
                                palette: palette,
                                selectedID: $selectedID,
                                sessionProgress: resumableProgress,
                                showsSkeleton: exercises.isEmpty
                            )
                        } else {
                            ContentUnavailableView("No exercises yet", systemImage: "rectangle.on.rectangle",
                                                   description: Text("Exercises for this concept appear here."))
                        }
                    }
                }
                .padding(.top, 12)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .safeAreaInset(edge: .bottom, spacing: carouselSpacing) {
                    if let exercise = selectedExercise {
                        VStack(spacing: RevioDesign.Spacing.small) {
                            ExerciseDetailsCard(
                                exercise: exercise,
                                palette: palette,
                                resumesSession: resumesSession,
                                usesCompactSpacing: usesCompactLayout
                            ) {
                                ExerciseCountdownView {
                                    if let auth, let savedSession {
                                        PracticeSessionView(auth: auth, launch: .resume(savedSession.sessionID))
                                    } else if let auth, exercise.isAvailableNow {
                                        PracticeSessionView(auth: auth, launch: .recall(.concept(concept.id)))
                                    } else if let auth {
                                        PracticeSessionView(auth: auth, exercise: exercise.exercise, conceptExerciseCount: catalog.count)
                                    } else {
                                        Text(exercise.exercise.question)
                                            .padding()
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 21)
                        .padding(.bottom, 16)
                    }
                }
            }
        }
        .onGeometryChange(for: Bool.self) { geometry in
            geometry.size.width <= 420
        } action: { usesCompactLayout = $0 }
        .foregroundStyle(.primary)
        .background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
        .toolbarBackgroundVisibility(.hidden, for: .tabBar)
        .navigationTitle(concept.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(concept.title)
                    .font(RevioDesign.Typography.pageTitle)
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .toolbar(error == nil ? .visible : .hidden, for: .navigationBar, .tabBar)
        .onChange(of: exercises.map(\.id)) { previous, current in
            guard !current.contains(where: { $0 == selectedID }) else { return }
            let previousIndex = previous.firstIndex { $0 == selectedID } ?? 0
            selectedID = current[safe: min(previousIndex, current.count - 1)]
        }
    }
}

struct HomeRefreshNotice: View {
    let model: ExerciseHomeModel

    var body: some View {
        HStack(spacing: RevioDesign.Spacing.small) {
            Label(model.refreshErrorTitle, systemImage: "exclamationmark.circle")
                .font(.footnote)
                .foregroundStyle(.secondary)

            Spacer()

            Button("Retry") { Task { await model.refreshAll(restartCatalog: true) } }
                .font(.footnote.weight(.semibold))
                .disabled(model.loading)
        }
        .padding(RevioDesign.Spacing.medium)
        .background(RevioDesign.Colors.surface, in: RoundedRectangle(cornerRadius: 12))
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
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
