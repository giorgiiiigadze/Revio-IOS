import SwiftUI

struct ExerciseHomeView: View {
    private let auth: AuthService?
    private let libraryRevision: Int
    private let firstName: String
    private let showProfile: () -> Void

    @Environment(\.scenePhase) private var scenePhase
    @State private var exercises: [HomeExercise] = []
    @State private var selectedID: UUID?
    @State private var detailExercise: HomeExercise?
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
                        openDetails: { detailExercise = $0 }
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
        .foregroundStyle(.primary)
        .background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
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
        .task(id: libraryRevision) { await refresh() }
        .task {
            guard auth != nil else { return }
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(30)) }
                catch { return }
                if scenePhase == .active { await refresh() }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .revioLearningChanged)) { _ in
            Task { await refresh() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await refresh() } }
        }
    }

    private func refresh() async {
        guard let auth, !loading, auth.hasSession else { return }
        loading = true
        defer { loading = false }
        do {
            let sources: [SourceMaterial] = try await PracticeService(auth: auth).pages("sources/")
            let dueConcepts = Set(try await RecallService(auth: auth).due().map(\.concept_id))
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
                        catalog.append(HomeExercise(exercise: exercise, sourceTitle: source.title.isEmpty ? "Practice" : source.title, isAvailableNow: dueConcepts.contains(exercise.concept_id)))
                    }
                }
            }
            try Task.checkCancellation()
            guard auth.hasSession else { return }
            let previousIndex = selectedIndex
            // Alternate badges while preserving each badge's exercise order.
            var badgePositions: [String: Int] = [:]
            let ranked = catalog.enumerated().map { index, item in
                let badge = item.sourceTitle.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                let position = badgePositions[badge, default: 0]
                badgePositions[badge] = position + 1
                return (item: item, position: position, originalIndex: index)
            }
            exercises = ranked.sorted {
                if $0.position == $1.position { return $0.originalIndex < $1.originalIndex }
                return $0.position < $1.position
            }.map(\.item)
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
