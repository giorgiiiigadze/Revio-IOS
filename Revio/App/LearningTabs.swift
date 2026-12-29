import SwiftUI

struct LearningTabs<Profile: View>: View {
    private enum Page: Hashable { case home, schedule, library, profile, addSource }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    let auth: AuthService
    let homeModel: ExerciseHomeModel
    let profile: () -> Profile
    @State private var learn: LearnModel
    @State private var selectedTab: Page = .home
    @State private var browsingSubjects = false
    @State private var showingAddSource = false
    @State private var toasts = ToastCenter()
    private var showsExerciseCatalog: Bool { selectedTab == .home || selectedTab == .library }
    /// Also keeps trying on the other tabs after a failure, so its toast can clear itself.
    private var refreshesHome: Bool { showsExerciseCatalog || homeModel.error != nil }
    /// Add source is an action, so choosing it opens a full page and leaves the current tab selected.
    private var tabSelection: Binding<Page> {
        Binding {
            selectedTab
        } set: { page in
            if page == .addSource { showingAddSource = true } else { selectedTab = page }
        }
    }
    /// Both roles set the tab apart from the others; the prominent one needs iOS 27.
    private var addSourceRole: TabRole {
        if #available(iOS 27.0, *) { .prominent } else { .search }
    }
    init(auth: AuthService, homeModel: ExerciseHomeModel, @ViewBuilder profile: @escaping () -> Profile) {
        self.auth = auth
        self.homeModel = homeModel
        self.profile = profile
        _learn = State(initialValue: LearnModel(service: KnowledgeService(auth: auth)))
    }
    var body: some View {
        TabView(selection: tabSelection) {
            Tab("Home", systemImage: "house", value: Page.home) {
                NavigationStack {
                    HomeView(model: homeModel, showLearn: { showingAddSource = true })
                }
            }
            Tab("Schedule", systemImage: "calendar", value: Page.schedule) {
                NavigationStack {
                    RecallScheduleView(auth: auth) { showingAddSource = true }
                }
            }
            Tab("Library", systemImage: "books.vertical", value: Page.library) {
                NavigationStack {
                    LibraryView(model: homeModel, browseSubjects: { browsingSubjects = true },
                                showLearn: { showingAddSource = true })
                        .navigationDestination(isPresented: $browsingSubjects) {
                            APIList(service: learn.service, path: "subjects/", title: "Subjects") { (subject: Subject) in
                                NavigationLink(subject.title) {
                                    SubjectView(model: learn, subject: subject)
                                }
                            }.id(learn.revision)
                        }
                }
            }
            Tab("Profile", systemImage: "person.crop.circle", value: Page.profile) {
                profile()
            }
            Tab("Add source", systemImage: "plus", value: Page.addSource, role: addSourceRole) {
                Color.clear
            }
        }
        .modifier(ToastHost(center: toasts, isActive: !showingAddSource, bottomPadding: ToastHost.aboveTabBar,
                            perform: performToastAction))
        .fullScreenCover(isPresented: $showingAddSource) {
            NavigationStack {
                LearnView(model: learn)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Close") { showingAddSource = false }
                        }
                    }
            }
            .modifier(ToastHost(center: toasts, perform: performToastAction))
            .modifier(PracticeSessionHost(onDismiss: refreshAfterPractice))
        }
        .modifier(PracticeSessionHost(onDismiss: refreshAfterPractice))
        .modifier(ToastEvents(toasts: toasts, learn: learn, homeModel: homeModel, isLearnVisible: showingAddSource))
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
            showingAddSource = true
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
