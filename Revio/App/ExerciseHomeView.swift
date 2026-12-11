import SwiftUI

struct ExerciseHomeView: View {
    let model: ExerciseHomeModel
    private let libraryRevision: Int
    private let firstName: String
    private let showProfile: () -> Void

    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedID: UUID?
    @State private var detailExercise: HomeExercise?
    @State private var hasAppeared = false

    init(model: ExerciseHomeModel, libraryRevision: Int, firstName: String, showProfile: @escaping () -> Void) {
        self.model = model
        self.libraryRevision = libraryRevision
        self.firstName = firstName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.showProfile = showProfile
        _selectedID = State(initialValue: model.exercises.first?.id)
    }

    #if DEBUG
    fileprivate init(samples: [HomeExercise]) {
        self.init(model: ExerciseHomeModel(samples: samples), libraryRevision: 0, firstName: "Alex", showProfile: {})
    }
    #endif

    private var selectedIndex: Int {
        model.exercises.firstIndex { $0.id == selectedID } ?? 0
    }

    var body: some View {
        let exercises = model.exercises
        let auth = model.auth
        let error = model.error
        let selectedExercise = exercises[safe: selectedIndex]
        let selectedPalette = selectedExercise.map { RevioBadgePalette.forBadge($0.sourceTitle) }
        let isDueForReview = selectedExercise?.isAvailableNow == true

        GeometryReader { geometry in
            VStack(spacing: 16) {
                if !exercises.isEmpty || (!model.loaded && error == nil) {
                    ExerciseCoverCarousel(
                        exercises: exercises,
                        selectedID: $selectedID,
                        openDetails: { detailExercise = $0 },
                        sessionProgress: model.sessionProgress,
                        showsSkeleton: exercises.isEmpty
                    )
                    .frame(height: geometry.size.width / 0.98)
                } else if error == nil {
                    ContentUnavailableView("No exercises yet", systemImage: "rectangle.on.rectangle",
                                           description: Text("Generate exercises from your study material in Learn."))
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
            .padding(.top, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .safeAreaInset(edge: .bottom, spacing: 16) {
            if let exercise = selectedExercise {
                let savedSession = model.sessionProgress[exercise.id]
                ExerciseDetailsCard(exercise: exercise, resumesSession: savedSession != nil) {
                    if let auth, let savedSession {
                        PracticeSessionView(auth: auth, launch: .resume(savedSession.sessionID))
                    } else if let auth {
                        PracticeSessionView(
                            auth: auth,
                            exercise: exercise.exercise,
                            conceptExerciseCount: exercises.filter { $0.exercise.concept_id == exercise.exercise.concept_id }.count
                        )
                    } else {
                        Text(exercise.exercise.question)
                            .padding()
                    }
                }
                .padding(.horizontal, 21)
                .padding(.bottom, 16)
            }
        }
        .foregroundStyle(.primary)
        .background {
            RevioDesign.Colors.tabPageBackground
                .overlay(alignment: .bottom) {
                    ZStack {
                        if isDueForReview {
                            RevioPremiumStyle.gradient
                                .transition(.opacity)
                        } else if let selectedPalette {
                            selectedPalette.base
                                .id(selectedPalette)
                                .transition(.opacity)
                        }
                    }
                    .frame(height: 160)
                    .mask {
                        LinearGradient(
                            colors: [.clear, .black.opacity(0.2)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
                    .animation(.easeInOut(duration: 0.35), value: selectedPalette)
                    .animation(.easeInOut(duration: 0.35), value: isDueForReview)
                }
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
        .toolbarBackgroundVisibility(.hidden, for: .tabBar)
        .sheet(item: $detailExercise) { exercise in
            ScrollView {
                Text(exercise.exercise.question)
                    .font(.custom("Sansation-Regular", size: 17, relativeTo: .body))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(24)
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.hidden)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button(action: showProfile) {
                    Group {
                        if let initial = firstName.first {
                            Text(String(initial))
                        } else {
                            Image(systemName: "person.fill")
                        }
                    }
                    .frame(width: 44, height: 44)
                    .glassEffect(.regular.interactive(), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Profile")
            }
            .sharedBackgroundVisibility(.hidden)
            ToolbarItem(placement: .topBarTrailing) {
                Button("Notifications", systemImage: "bell.fill") {}
                    .labelStyle(.iconOnly)
            }
        }
        .onChange(of: exercises.map(\.id)) { previous, current in
            guard !current.contains(where: { $0 == selectedID }) else { return }
            let previousIndex = previous.firstIndex { $0 == selectedID } ?? 0
            selectedID = current[safe: min(previousIndex, current.count - 1)]
        }
        .onChange(of: libraryRevision) { _, _ in
            Task { await model.refresh() }
        }
        .onAppear {
            if hasAppeared {
                Task { await model.refreshSessionProgress() }
            }
            hasAppeared = true
        }
        .task {
            guard auth != nil else { return }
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
            if phase == .active { Task { await model.refresh() } }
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
        Color.clear.tabItem { Label("Learn", systemImage: "pencil") }
        Color.clear.tabItem { Label("Library", systemImage: "books.vertical") }
        Color.clear.tabItem { Label("Schedule", systemImage: "calendar") }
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
        Color.clear.tabItem { Label("Learn", systemImage: "pencil") }
        Color.clear.tabItem { Label("Library", systemImage: "books.vertical") }
        Color.clear.tabItem { Label("Schedule", systemImage: "calendar") }
    }
    .preferredColorScheme(.light)
    .tint(.black)
}
#endif
