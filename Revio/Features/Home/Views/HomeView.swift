import SwiftUI

struct HomeView: View {
    let model: ExerciseHomeModel
    let showLearn: () -> Void

    @Environment(ToastCenter.self) private var toasts: ToastCenter?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visibleConceptID: UUID?
    @State private var presentedSection: PresentedSection?

    /// Keeps the banner's color at the moment it was tapped.
    private struct PresentedSection: Identifiable {
        let section: HomeSection
        let palette: RevioBadgePalette
        var id: String { section.id }
    }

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
                                           upcomingReviews: upcomingReviews, xpTotal: 24, hasStudiedToday: true))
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
        .toolbar { ExerciseHomeHeader(auth: model.auth, level: model.level, hasStudiedToday: model.hasStudiedToday) }
        .onChange(of: presentedSection != nil) { _, isCovered in toasts?.isCovered = isCovered }
        .fullScreenCover(item: $presentedSection) { presented in
            SectionPageView(model: model, section: presented.section, palette: presented.palette)
        }
    }

    private var homeContent: some View {
        let sections = model.sections
        let concepts = sections.flatMap(\.concepts)
        let visibleConcept = concepts.first { $0.id == visibleConceptID } ?? concepts.first
        let visibleSection = visibleConcept.flatMap { concept in
            sections.first { $0.id == concept.subjectKey }
        }
        let showsFirstRecallCard = model.loaded && model.error == nil && !model.hasScheduledRecalls
        return ScrollView {
            VStack(spacing: RevioDesign.Spacing.large) {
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
                    .transformEnvironment(\.coversPracticeProgress) { isCovered in
                        if presentedSection != nil { isCovered = true }
                    }
                }

                if showsFirstRecallCard {
                    ScheduleFirstRecallCard()
                        .padding(.horizontal, RevioDesign.Spacing.page)
                }
            }
            .frame(maxWidth: 600)
            .padding(.vertical, RevioDesign.Spacing.large)
            .frame(maxWidth: .infinity)
        }
        .refreshable { await model.refreshAll(restartCatalog: true) }
        .background {
            if model.loaded, let visibleConcept {
                bottomGlow(palette: visibleConcept.palette, isDue: visibleConcept.dueCount > 0)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if let section = visibleSection, let visibleConcept {
                HomeSectionContainer(
                    title: "Section \(section.number), \(section.title)",
                    subtitle: section.tagline,
                    palette: visibleConcept.palette
                ) {
                    presentedSection = PresentedSection(section: section, palette: visibleConcept.palette)
                }
                .accessibilityHint("Opens this section")
                .padding(.horizontal, RevioDesign.Spacing.page)
                .frame(maxWidth: 600)
                .padding(.top, RevioDesign.Spacing.large)
            }
        }
    }

    private func bottomGlow(palette: RevioBadgePalette, isDue: Bool) -> some View {
        let colors = isDue ? RevioDesign.Colors.premiumReviewPalette : [palette.glow, palette.glow]
        let opacity = isDue ? 0.10 : 0.14
        let glowID = isDue ? "review" : palette.rawValue

        return ZStack {
            BottomGlow(colors: colors, height: 220, opacity: opacity)
                .id(glowID)
                .transition(.opacity)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: glowID)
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
