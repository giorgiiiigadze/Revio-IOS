import SwiftUI

struct LearningTabs<Profile: View>: View {
    private enum Tab: Hashable { case home, schedule, library, profile }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    let auth: AuthService
    let homeModel: ExerciseHomeModel
    let profile: () -> Profile
    @State private var learn: LearnModel
    @State private var selectedTab: Tab = .home
    @State private var browsingSubjects = false
    @State private var showingLearn = false
    @State private var showingSourceSheet = false
    @State private var toasts = ToastCenter()
    private var showsExerciseCatalog: Bool { selectedTab == .home || selectedTab == .library }
    /// Also keeps trying on the other tabs after a failure, so its toast can clear itself.
    private var refreshesHome: Bool { showsExerciseCatalog || homeModel.error != nil }
    private var isLearnVisible: Bool { showingSourceSheet || (selectedTab == .library && showingLearn) }
    init(auth: AuthService, homeModel: ExerciseHomeModel, @ViewBuilder profile: @escaping () -> Profile) {
        self.auth = auth
        self.homeModel = homeModel
        self.profile = profile
        _learn = State(initialValue: LearnModel(service: KnowledgeService(auth: auth)))
    }
    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                HomeView(model: homeModel, showLearn: { showingSourceSheet = true })
            }
            .tabItem { Label("Home", systemImage: "house") }.tag(Tab.home)
            NavigationStack {
                RecallScheduleView(auth: auth) { showingSourceSheet = true }
            }
            .tabItem { Label("Schedule", systemImage: "calendar") }.tag(Tab.schedule)
            NavigationStack {
                LibraryView(model: homeModel, browseSubjects: { browsingSubjects = true }, showLearn: { showingLearn = true })
                    .navigationDestination(isPresented: $showingLearn) {
                        LearnView(model: learn)
                    }
                    .navigationDestination(isPresented: $browsingSubjects) {
                        APIList(service: learn.service, path: "subjects/", title: "Subjects") { (subject: Subject) in
                            NavigationLink(subject.title) {
                                SubjectView(model: learn, subject: subject)
                            }
                        }.id(learn.revision)
                    }
            }.tabItem { Label("Library", systemImage: "books.vertical") }.tag(Tab.library)
            profile()
                .tabItem { Label("Profile", systemImage: "person.crop.circle") }.tag(Tab.profile)
        }
        .modifier(ToastHost(center: toasts, isActive: !showingSourceSheet, bottomPadding: ToastHost.aboveTabBar,
                            perform: performToastAction))
        .sheet(isPresented: $showingSourceSheet) {
            NavigationStack {
                LearnView(model: learn)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Close") { showingSourceSheet = false }
                        }
                    }
            }
            .modifier(ToastHost(center: toasts, perform: performToastAction))
            .modifier(PracticeSessionHost(onDismiss: refreshAfterPractice))
        }
        .modifier(PracticeSessionHost(onDismiss: refreshAfterPractice))
        .modifier(ToastEvents(toasts: toasts, learn: learn, homeModel: homeModel, isLearnVisible: isLearnVisible))
        .environment(toasts)
        .tint(colorScheme == .dark ? .white : .black)
        .task(id: selectedTab) {
            if scenePhase == .active, refreshesHome { await homeModel.refreshAll(force: false) }
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(30)) }
                catch { return }
                if scenePhase == .active, refreshesHome { await homeModel.refreshAll(force: false) }
            }
        }
        .onChange(of: learn.revision) { _, _ in
            homeModel.invalidateCatalog()
            homeModel.invalidateLiveData()
            if showsExerciseCatalog { Task { await homeModel.refreshAll(force: false) } }
        }
        .onReceive(NotificationCenter.default.publisher(for: .revioLearningChanged)) { notification in
            guard let changedAuth = notification.object as? AuthService, changedAuth === auth else { return }
            homeModel.invalidateCatalog()
            homeModel.invalidateLiveData()
            if showsExerciseCatalog { Task { await homeModel.refreshAll(force: false) } }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
            homeModel.invalidateLiveData()
            if showsExerciseCatalog { Task { await homeModel.refreshAll(force: false) } }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active, showsExerciseCatalog {
                Task { await homeModel.refreshAll(force: false) }
            }
        }
    }

    private func performToastAction(_ action: ToastAction, session: Binding<PracticeSessionPresentation?>?) {
        switch action {
        case .openLearn:
            showingSourceSheet = true
        case .review(let scope):
            session?.wrappedValue = PracticeSessionPresentation(destination: AnyView(
                ExerciseCountdownView { PracticeSessionView(auth: auth, launch: .recall(scope)) }
            ))
        case .retryRefresh:
            Task {
                await homeModel.refreshAll(restartCatalog: true)
                // The same failure again changes nothing the toast events can see.
                if let toast = homeModel.refreshFailureToast { toasts.show(toast) }
            }
        }
    }

    private func refreshAfterPractice() {
        homeModel.invalidateLiveData()
        if showsExerciseCatalog { Task { await homeModel.refreshAll(force: false) } }
    }
}
