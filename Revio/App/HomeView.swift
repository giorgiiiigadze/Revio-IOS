import SwiftUI

struct HomeView: View {
    let model: ExerciseHomeModel
    private let libraryRevision: Int

    @Environment(\.scenePhase) private var scenePhase
    @State private var visibleConceptID: UUID?

    init(model: ExerciseHomeModel, libraryRevision: Int) {
        self.model = model
        self.libraryRevision = libraryRevision
    }

    #if DEBUG
    fileprivate init(samples: [HomeExercise]) {
        let completed = Set(samples.prefix(1).map(\.id))
        self.init(model: ExerciseHomeModel(samples: samples, completedExerciseIDs: completed), libraryRevision: 0)
    }
    #endif

    var body: some View {
        let concepts = model.concepts
        let visibleConcept = concepts.first { $0.id == visibleConceptID } ?? concepts.first
        ScrollView {
            VStack(spacing: 16) {
                if !model.loaded && model.error == nil {
                    ProgressView("Loading concepts…")
                        .frame(maxWidth: .infinity)
                } else if let error = model.error {
                    VStack(spacing: 8) {
                        Text(error).font(.subheadline)
                        Button("Retry") { Task { await model.refreshAll() } }
                            .buttonStyle(.bordered)
                    }
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 21)
                    .frame(maxWidth: .infinity)
                } else if concepts.isEmpty {
                    ContentUnavailableView("No concepts yet", systemImage: "rectangle.on.rectangle",
                                           description: Text("Generate exercises from your study material in Learn."))
                }

                if visibleConcept != nil {
                    HomeConceptCarousel(concepts: concepts, visibleConceptID: $visibleConceptID) { concept in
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

                    VStack(spacing: 20) {
                        SectionDivider(title: "Coming Up")
                        ReviewExerciseContainer(
                            title: "What is the main purpose of an activation function in a neural network?",
                            subtitle: "Tomorrow · 2:10 AM",
                            subtitleAboveTitle: true,
                            isClickable: false
                        )
                    }
                    .padding(.horizontal, 21)
                    .padding(.top, 8)
                }
            }
            .frame(maxWidth: 600)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if let visibleConcept {
                let precedingConcepts = concepts.prefix { $0.subjectKey != visibleConcept.subjectKey }
                let sectionNumber = Set(precedingConcepts.map(\.subjectKey)).count + 1

                HomeSectionContainer(
                    title: "Section \(sectionNumber), \(visibleConcept.subjectTitle)",
                    subtitle: "Refresh your knowledge",
                    palette: visibleConcept.palette
                )
                .padding(.horizontal, 21)
                .transaction {
                    $0.animation = nil
                    $0.disablesAnimations = true
                }
                .frame(maxWidth: 600)
                .padding(.top, 16)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
        .toolbarBackgroundVisibility(.hidden, for: .tabBar)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar { ExerciseHomeHeader() }
        .task(id: libraryRevision) { await model.refreshAll() }
        .task {
            guard model.auth != nil else { return }
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(30)) }
                catch { return }
                if scenePhase == .active { await model.refreshAll() }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .revioLearningChanged)) { _ in
            Task { await model.refreshAll(restartCatalog: true) }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await model.refreshAll() } }
        }
    }
}

private struct ConceptExercisesView: View {
    let model: ExerciseHomeModel
    let concept: HomeConcept

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedID: UUID?
    @State private var usesCompactLayout = false
    var body: some View {
        let catalog = model.exercises.filter { $0.exercise.concept_id == concept.id }
        let resumableProgress = model.sessionProgress
        let resumable = catalog.filter { resumableProgress[$0.id] != nil }
        let due = catalog.filter { $0.isAvailableNow && resumableProgress[$0.id] == nil }
        let other = catalog.filter { !$0.isAvailableNow && resumableProgress[$0.id] == nil }
        let exercises = resumable + due + other
        let auth = model.auth
        let error = model.error
        let selectedExercise = exercises.first { $0.id == selectedID } ?? exercises.first
        let palette = concept.palette
        let savedSession = selectedExercise.flatMap { resumableProgress[$0.id] }
        let resumesSession = savedSession != nil
        let carouselSpacing: CGFloat = usesCompactLayout ? 8 : 16

        VStack(spacing: carouselSpacing) {
            VStack(spacing: 16) {
                if !exercises.isEmpty || (!model.loaded && error == nil) {
                    ExerciseCoverCarousel(
                        exercises: exercises,
                        palette: palette,
                        selectedID: $selectedID,
                        sessionProgress: resumableProgress,
                        showsSkeleton: exercises.isEmpty
                    )
                } else if error == nil {
                    ContentUnavailableView("No exercises yet", systemImage: "rectangle.on.rectangle",
                                           description: Text("Exercises for this concept appear here."))
                }

                if let error {
                    VStack(spacing: 8) {
                        Text(error).font(.subheadline).multilineTextAlignment(.center)
                        Button("Retry") { Task { await model.refresh() } }
                            .buttonStyle(.bordered)
                    }
                    .padding(.horizontal, 20)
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
        .onGeometryChange(for: Bool.self) { geometry in
            geometry.size.width <= 420
        } action: { usesCompactLayout = $0 }
        .foregroundStyle(.primary)
        .background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
        .toolbarBackgroundVisibility(.hidden, for: .tabBar)
        .navigationTitle(concept.title)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Back", systemImage: "chevron.backward") { dismiss() }
                    .labelStyle(.iconOnly)
                    .font(.headline.weight(.bold))
                    .buttonStyle(RevioPlainButtonStyle())
            }
            .sharedBackgroundVisibility(.hidden)

            ToolbarItem(placement: .principal) {
                Text(concept.title)
                    .font(.custom("Sansation-Bold", size: 17, relativeTo: .headline))
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .toolbar(.visible, for: .navigationBar)
        .onChange(of: exercises.map(\.id)) { previous, current in
            guard !current.contains(where: { $0 == selectedID }) else { return }
            let previousIndex = previous.firstIndex { $0 == selectedID } ?? 0
            selectedID = current[safe: min(previousIndex, current.count - 1)]
        }
        .onAppear {
            Task { await model.refreshAll() }
        }
        .task {
            guard auth != nil else { return }
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(30)) }
                catch { return }
                if scenePhase == .active {
                    await model.refreshAll()
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .revioLearningChanged)) { _ in
            Task { await model.refreshAll() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await model.refreshAll() }
            }
        }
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
