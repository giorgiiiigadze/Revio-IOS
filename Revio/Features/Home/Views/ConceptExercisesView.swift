import SwiftUI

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
        let carouselSpacing: CGFloat = usesCompactLayout ? 8 : 16

        Group {
            if let error {
                ServerUnavailableView(failure: error, isRetrying: model.loading) {
                    Task { await model.refreshAll(restartCatalog: true) }
                }
            } else {
                VStack(spacing: carouselSpacing) {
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
                                savedSession: savedSession,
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
        // After a session moves on to another question, show the card that continues it.
        .onChange(of: model.loaded ? resumable.map(\.id) : nil) { previous, current in
            guard let previous, let next = current?.first(where: { !previous.contains($0) }) else { return }
            selectedID = next
        }
        .onChange(of: exercises.map(\.id)) { previous, current in
            guard !current.contains(where: { $0 == selectedID }) else { return }
            let previousIndex = previous.firstIndex { $0 == selectedID } ?? 0
            selectedID = current[safe: min(previousIndex, current.count - 1)]
        }
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
