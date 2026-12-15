import SwiftUI

struct ExerciseHomeView: View {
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

            if let visibleConcept {
                ExerciseHomeMascotMessage(message: mascotMessage(for: visibleConcept, among: concepts))
                    .padding(.horizontal, 21)

                HomeConceptCarousel(concepts: concepts, visibleConceptID: $visibleConceptID) { concept in
                    HomeConceptCard(concept: concept) {
                        ConceptExercisesView(model: model, concept: concept)
                    } review: {
                        if let auth = model.auth {
                            PracticeSessionView(auth: auth, launch: .recall(.concept(concept.id), excludingInactive: true))
                        } else {
                            Text(concept.exercises.first(where: \.isAvailableNow)?.exercise.question ?? concept.title)
                                .padding()
                        }
                    }
                }
            }
        }
        .frame(maxWidth: 600)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background {
            ConceptPageBackground(accent: RevioPremiumStyle.gradient,
                                  showsAccent: (visibleConcept?.dueCount ?? 0) > 0)
        }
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
            Task { await model.refreshAll() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await model.refreshAll() } }
        }
    }

    private func mascotMessage(for concept: HomeConcept, among concepts: [HomeConcept]) -> String {
        let subject = concept.subjectTitle
        let subjectConcepts = concepts.filter { $0.subjectKey == concept.subjectKey }
        let completed = subjectConcepts.reduce(0) { $0 + $1.completedCount }
        let total = subjectConcepts.reduce(0) { $0 + $1.exercises.count }

        if completed == 0 {
            return String(localized: "Up for some \(subject)?")
        }
        if completed == total {
            return String(localized: "\(subject) done. High five!")
        }
        return String(localized: "\(subject): \(completed) down, \(total - completed) to go!")
    }
}

private struct ConceptPageBackground<Accent: ShapeStyle>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let accent: Accent
    var showsAccent = true

    var body: some View {
        RevioDesign.Colors.tabPageBackground
            .overlay(alignment: .bottom) {
                ZStack {
                    if showsAccent {
                        Rectangle()
                            .fill(accent)
                            .mask {
                                LinearGradient(
                                    colors: [.clear, .black.opacity(0.2)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            }
                            .transition(.opacity)
                    }
                }
                .frame(height: 160)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: showsAccent)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
    }
}

private struct ConceptExercisesView: View {
    let model: ExerciseHomeModel
    let concept: HomeConcept

    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedID: UUID?
    @State private var resumeClock = Date.now
    @State private var usesCompactLayout = false
    @State private var confirmingEndSession = false
    @State private var sessionToEnd: UUID?
    @State private var endingSessionID: UUID?
    @State private var endSessionError: String?

    var body: some View {
        let catalog = model.exercises.filter { $0.exercise.concept_id == concept.id }
        let resumableProgress = model.sessionProgress.filter { $0.value.canResumeOnHome(at: resumeClock) }
        let resumable = catalog.filter { resumableProgress[$0.id] != nil }
        let due = catalog.filter { $0.isAvailableNow && resumableProgress[$0.id] == nil }
        let other = catalog.filter { !$0.isAvailableNow && resumableProgress[$0.id] == nil }
        let exercises = resumable + due + other
        let nextDeadline = resumableProgress.values.compactMap(\.homeResumeDeadline).min()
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
                        usesCompactSpacing: usesCompactLayout,
                        onEndSession: savedSession.map { session in
                            {
                                sessionToEnd = session.sessionID
                                confirmingEndSession = true
                            }
                        }
                    ) {
                        ExerciseCountdownView {
                            if let auth, let savedSession {
                                PracticeSessionView(auth: auth, launch: .resume(savedSession.sessionID))
                            } else if let auth, exercise.isAvailableNow {
                                PracticeSessionView(auth: auth, launch: .recall(.concept(concept.id), excludingInactive: true))
                            } else if let auth {
                                PracticeSessionView(auth: auth, exercise: exercise.exercise, conceptExerciseCount: catalog.count)
                            } else {
                                Text(exercise.exercise.question)
                                    .padding()
                            }
                        }
                    }
                    .disabled(endingSessionID != nil)
                }
                .padding(.horizontal, 21)
                .padding(.bottom, 16)
            }
        }
        .onGeometryChange(for: Bool.self) { geometry in
            geometry.size.width <= 420
        } action: { usesCompactLayout = $0 }
        .foregroundStyle(.primary)
        .background(ConceptPageBackground(accent: palette.base))
        .toolbarBackgroundVisibility(.hidden, for: .tabBar)
        .navigationTitle(concept.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .confirmationDialog("End this session?", isPresented: $confirmingEndSession, presenting: sessionToEnd) { id in
            Button("End session", role: .destructive) { Task { await endSession(id) } }
        } message: { _ in
            Text("Recorded answers remain saved. This session will no longer accept answers.")
        }
        .alert("Couldn’t end session", isPresented: Binding(
            get: { endSessionError != nil },
            set: { if !$0 { endSessionError = nil } }
        ), presenting: endSessionError) { _ in
            Button("OK", role: .cancel) {}
        } message: { message in
            Text(message)
        }
        .onChange(of: exercises.map(\.id)) { previous, current in
            guard !current.contains(where: { $0 == selectedID }) else { return }
            let previousIndex = previous.firstIndex { $0 == selectedID } ?? 0
            selectedID = current[safe: min(previousIndex, current.count - 1)]
        }
        .onAppear {
            resumeClock = .now
            Task { await model.refreshAll() }
        }
        .task(id: nextDeadline) {
            guard let nextDeadline else { return }
            do {
                try await Task.sleep(for: .seconds(max(0, nextDeadline.timeIntervalSinceNow)))
                resumeClock = .now
            } catch {
                return
            }
        }
        .task {
            guard auth != nil else { return }
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(30)) }
                catch { return }
                if scenePhase == .active {
                    resumeClock = .now
                    await model.refreshAll()
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .revioLearningChanged)) { _ in
            Task { await model.refreshAll() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                resumeClock = .now
                Task { await model.refreshAll() }
            }
        }
    }

    private func endSession(_ id: UUID) async {
        guard endingSessionID == nil else { return }
        endingSessionID = id
        defer { endingSessionID = nil }

        do {
            try await model.endSession(id)
        } catch {
            endSessionError = learningError(error)
        }
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

#if DEBUG
#Preview("Exercise Home — Dark") {
    TabView {
        NavigationStack { ExerciseHomeView(samples: homePreviewExercises) }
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
#Preview("Exercise Home — Light") {
    TabView {
        NavigationStack { ExerciseHomeView(samples: homePreviewExercises) }
            .tabItem { Label("Home", systemImage: "house") }
        Color.clear.tabItem { Label("Schedule", systemImage: "calendar") }
        Color.clear.tabItem { Label("Learn", systemImage: "pencil") }
        Color.clear.tabItem { Label("Library", systemImage: "books.vertical") }
    }
    .preferredColorScheme(.light)
    .tint(.black)
}
#endif
