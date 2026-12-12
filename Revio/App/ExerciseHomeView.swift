import SwiftUI

struct ExerciseHomeView: View {
    let model: ExerciseHomeModel
    private let libraryRevision: Int

    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedID: UUID?
    @State private var hasAppeared = false
    @State private var resumeClock = Date.now

    init(model: ExerciseHomeModel, libraryRevision: Int) {
        self.model = model
        self.libraryRevision = libraryRevision
        let progress = model.sessionProgress
        let now = Date.now
        let firstResume = model.exercises.first { progress[$0.id]?.canResumeOnHome(at: now) == true }
        _selectedID = State(initialValue: firstResume?.id ?? model.exercises.first(where: \.isAvailableNow)?.id)
    }

    #if DEBUG
    fileprivate init(samples: [HomeExercise]) {
        self.init(model: ExerciseHomeModel(samples: samples), libraryRevision: 0)
    }
    #endif

    var body: some View {
        let resumableProgress = model.sessionProgress.filter { $0.value.canResumeOnHome(at: resumeClock) }
        let resumable = model.exercises.filter { resumableProgress[$0.id] != nil }
        let due = model.exercises.filter { $0.isAvailableNow && resumableProgress[$0.id] == nil }
        let exercises = resumable + due
        let nextDeadline = resumableProgress.values.compactMap(\.homeResumeDeadline).min()
        let auth = model.auth
        let error = model.error
        let selectedExercise = exercises.first { $0.id == selectedID } ?? exercises.first
        let selectedPalette = selectedExercise.map { RevioBadgePalette.forBadge($0.sourceTitle) }
        let savedSession = selectedExercise.flatMap { resumableProgress[$0.id] }
        let resumesSession = savedSession != nil
        let usesPremiumStyle = selectedExercise?.isAvailableNow == true && !resumesSession

        VStack(spacing: 16) {
            ExerciseHomeHeader()

            if !exercises.isEmpty || (!model.loaded && error == nil) {
                ExerciseCoverCarousel(
                    exercises: exercises,
                    selectedID: $selectedID,
                    sessionProgress: resumableProgress,
                    showsSkeleton: exercises.isEmpty
                )
            } else if error == nil && model.exercises.isEmpty {
                ContentUnavailableView("No exercises yet", systemImage: "rectangle.on.rectangle",
                                       description: Text("Generate exercises from your study material in Learn."))
            } else if error == nil {
                ContentUnavailableView("No exercises due", systemImage: "checkmark.circle",
                                       description: Text("You’re caught up on reviews."))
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
        .safeAreaInset(edge: .bottom, spacing: 16) {
            if let exercise = selectedExercise {
                VStack(spacing: RevioDesign.Spacing.small) {
                    if exercises.count == 1 {
                        Text("One thing to work on")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }

                    ExerciseDetailsCard(exercise: exercise, resumesSession: resumesSession) {
                        ExerciseCountdownView {
                            if let auth, let savedSession {
                                PracticeSessionView(auth: auth, launch: .resume(savedSession.sessionID))
                            } else if let auth {
                                PracticeSessionView(auth: auth, launch: .recall(.concept(exercise.exercise.concept_id), excludingInactive: true))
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
        .foregroundStyle(.primary)
        .background {
            RevioDesign.Colors.tabPageBackground
                .overlay(alignment: .bottom) {
                    ZStack {
                        if usesPremiumStyle {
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
                    .animation(.easeInOut(duration: 0.35), value: usesPremiumStyle)
                }
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
        .toolbarBackgroundVisibility(.hidden, for: .tabBar)
        .toolbar(.hidden, for: .navigationBar)
        .onChange(of: exercises.map(\.id)) { previous, current in
            guard !current.contains(where: { $0 == selectedID }) else { return }
            let previousIndex = previous.firstIndex { $0 == selectedID } ?? 0
            selectedID = current[safe: min(previousIndex, current.count - 1)]
        }
        .onChange(of: libraryRevision) { _, _ in
            Task { await model.refresh() }
        }
        .onAppear {
            resumeClock = .now
            if hasAppeared {
                Task { await model.refreshSessionProgress() }
            }
            hasAppeared = true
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
