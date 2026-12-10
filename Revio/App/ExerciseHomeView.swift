import SwiftUI

struct ExerciseHomeView: View {
    private let auth: AuthService?
    private let libraryRevision: Int
    private let firstName: String
    private let showProfile: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var exercises: [HomeExercise] = []
    @State private var selectedID: UUID?
    @State private var loaded = false
    @State private var loading = false
    @State private var error: String?

    init(auth: AuthService, libraryRevision: Int, firstName: String, showProfile: @escaping () -> Void) {
        self.auth = auth
        self.libraryRevision = libraryRevision
        self.firstName = firstName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.showProfile = showProfile
    }

    #if DEBUG
    fileprivate init(samples: [HomeExercise]) {
        auth = nil
        libraryRevision = 0
        firstName = "Alex"
        showProfile = {}
        _exercises = State(initialValue: samples)
        _selectedID = State(initialValue: samples.first?.id)
        _loaded = State(initialValue: true)
    }
    #endif

    private var selectedIndex: Int {
        exercises.firstIndex { $0.id == selectedID } ?? 0
    }

    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 16) {
                if !exercises.isEmpty {
                    ExerciseCoverCarousel(
                        exercises: exercises,
                        selectedID: $selectedID,
                        select: select
                    )
                    .frame(height: geometry.size.width / 0.98)
                } else if error == nil {
                    if loaded {
                        ContentUnavailableView("No exercises yet", systemImage: "rectangle.on.rectangle",
                                               description: Text("Generate exercises from your study material in Learn."))
                    } else {
                        ProgressView("Loading exercises…")
                    }
                }
    
                if let error {
                    VStack(spacing: 8) {
                        Text(error).font(.subheadline).multilineTextAlignment(.center)
                        Button("Retry") { Task { await refresh() } }
                            .buttonStyle(.bordered)
                    }
                    .padding(.horizontal, 20)
                }
            }
            .padding(.top, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .safeAreaInset(edge: .bottom, spacing: 16) {
            if let exercise = exercises[safe: selectedIndex] {
                ExerciseDetailsCard(exercise: exercise) {
                    if let auth {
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
        .foregroundStyle(.white)
        .background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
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
                    .frame(width: 24, height: 24)
                }
                .buttonBorderShape(.circle)
                .accessibilityLabel("Profile")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Notifications", systemImage: "bell.fill") {}
                    .labelStyle(.iconOnly)
            }
        }
        .task(id: libraryRevision) { await refresh() }
        .onReceive(NotificationCenter.default.publisher(for: .revioLearningChanged)) { _ in
            Task { await refresh() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await refresh() } }
        }
    }

    private func select(_ id: UUID) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
            selectedID = id
        }
    }

    private func refresh() async {
        guard let auth, !loading, auth.hasSession else { return }
        loading = true
        defer { loading = false }
        do {
            let sources: [SourceMaterial] = try await PracticeService(auth: auth).pages("sources/")
            let service = ExerciseService(auth: auth)
            var catalog: [HomeExercise] = []
            var seen = Set<UUID>()
            for source in sources {
                try Task.checkCancellation()
                for exercise in try await service.exercises(.source(source.id)) {
                    switch exercise.content {
                    case .invalid, .unsupported: continue
                    default: break
                    }
                    if seen.insert(exercise.id).inserted {
                        catalog.append(HomeExercise(exercise: exercise, sourceTitle: source.title.isEmpty ? "Practice" : source.title))
                    }
                }
            }
            try Task.checkCancellation()
            guard auth.hasSession else { return }
            let previousIndex = selectedIndex
            exercises = catalog
            if !exercises.contains(where: { $0.id == selectedID }) {
                selectedID = exercises[safe: min(previousIndex, exercises.count - 1)]?.id
            }
            loaded = true
            error = nil
        } catch {
            guard !Task.isCancelled, auth.hasSession else { return }
            self.error = learningError(error)
        }
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

#if DEBUG
#Preview("Exercise Home") {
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
