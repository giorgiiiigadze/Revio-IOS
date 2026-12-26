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
    private var showsExerciseCatalog: Bool { selectedTab == .home || selectedTab == .library }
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
        .sheet(isPresented: $showingSourceSheet) {
            NavigationStack {
                LearnView(model: learn)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Close") { showingSourceSheet = false }
                        }
                    }
            }
            .modifier(PracticeSessionHost(onDismiss: refreshAfterPractice))
        }
        .modifier(PracticeSessionHost(onDismiss: refreshAfterPractice))
        .tint(colorScheme == .dark ? .white : .black)
        .task(id: selectedTab) {
            guard showsExerciseCatalog else { return }
            if scenePhase == .active { await homeModel.refreshAll(force: false) }
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(30)) }
                catch { return }
                if scenePhase == .active { await homeModel.refreshAll(force: false) }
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

    private func refreshAfterPractice() {
        homeModel.invalidateLiveData()
        if showsExerciseCatalog { Task { await homeModel.refreshAll(force: false) } }
    }
}

struct LearnView: View {
    @Bindable var model: LearnModel
    @State private var showingSources = false
    var body: some View {
        List {
            Section("What would you like to learn?") {
                Picker("Source type", selection: $model.type) {
                    Text("Study notes").tag(SourceType.text)
                    Text("Learning prompt").tag(SourceType.prompt)
                }
                .pickerStyle(.segmented)
                TextEditor(text: $model.text).frame(minHeight: 160)
                    .accessibilityLabel(model.type == .text ? "Study notes" : "Learning prompt")
                Button("Generate knowledge") { Task { await model.submit() } }
                    .disabled(!model.valid || model.busy || model.source != nil)
            }.disabled(model.busy || model.source != nil)
            if model.busy {
                ProgressView(model.phase == .submitting ? "Submitting your information…" :
                    model.phase == .loading ? "Loading generated knowledge…" : "Generating your knowledge…")
            }
            if let error = model.error { Text(error).foregroundStyle(RevioDesign.Colors.error) }
            if let source = model.source {
                Section(source.title.isEmpty ? "Current source" : source.title) {
                    if let type = SourceType(rawValue: source.source_type) {
                        LabeledContent("Source type", value: type == .prompt ? "Learning prompt" : "Study notes")
                    }
                    LabeledContent("Status", value: source.status.rawValue)
                    Button("Check status") { Task { await model.recover() } }
                    if source.knowledge_generated != true && (source.status == .failed || source.status == .pending || source.status == .processing) {
                        Button("Retry processing existing source") { Task { await model.recover(retry: true) } }
                    }
                    Button("Start a new source") { model.reset() }
                }.disabled(model.busy)
            }
            if let knowledge = model.knowledge {
                if let source = model.source {
                    SourcePracticeView(source: source, auth: model.service.auth) { await model.recover() }
                        .id(source.id)
                }
                KnowledgeRows(knowledge: knowledge, model: model)
            }
            Section("Previous sources") {
                Button("View sources and recover processing") { showingSources = true }
            }
        }
        .scrollContentBackground(.hidden)
        .background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
        .navigationTitle("Learn")
        .task(id: model.additionalExercisesSourceID) { await model.waitForAdditionalExercises() }
        .navigationDestination(isPresented: $showingSources) {
            APIList(service: model.service, path: "sources/", title: "Sources") { (source: SourceMaterial) in
                Button {
                    showingSources = false
                    Task { await model.recover(source) }
                } label: {
                    VStack(alignment: .leading) {
                        Text(source.title.isEmpty ? "Untitled source" : source.title)
                        Text(source.status.rawValue).font(.caption)
                    }
                }.disabled(model.busy)
            }
        }
    }
}

struct KnowledgeRows: View {
    let knowledge: SourceKnowledge
    let model: LearnModel
    var body: some View {
        if knowledge.concepts.isEmpty { Text("No generated knowledge is available yet.") }
        ForEach(knowledge.subjects) { subject in
            Section(subject.title) {
                ForEach(knowledge.topics.filter { $0.subject == subject.id }) { topic in
                    DisclosureGroup(topic.title) {
                        ForEach(knowledge.concepts.filter { $0.topic == topic.id }) { concept in
                            NavigationLink(concept.title) { ConceptView(concept: concept, model: model) }
                        }
                    }
                }
            }
        }
    }
}

struct APIList<Item: Decodable & Identifiable, Row: View>: View {
    let service: KnowledgeService
    let path: String
    let title: String
    @ViewBuilder var row: (Item) -> Row
    @State private var items: [Item] = []
    @State private var next: String?
    @State private var busy = false
    @State private var loaded = false
    @State private var error: String?
    @State private var retryReset = true
    @State private var loadRevision = 0
    var body: some View {
        List {
            ForEach(items) { item in row(item) }
            if busy { ProgressView("Loading…") }
            if loaded && items.isEmpty && error == nil { Text("Nothing here yet. Add study material to get started.") }
            if let error { Text(error).foregroundStyle(RevioDesign.Colors.error); Button("Retry") { Task { await load(reset: retryReset) } } }
            if next != nil { Button("Load more") { Task { await load(reset: false) } }.disabled(busy) }
        }
        .scrollContentBackground(.hidden)
        .background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
        .navigationTitle(title)
        .task { if !loaded { await load(reset: true) } }
        .onReceive(NotificationCenter.default.publisher(for: .revioLearningChanged)) { _ in Task { await load(reset: true) } }
        .refreshable { await load(reset: true) }
    }
    private func load(reset: Bool) async {
        guard reset || !busy else { return }
        loadRevision += 1
        let revision = loadRevision
        busy = true; error = nil
        defer { if revision == loadRevision { busy = false } }
        do {
            let page: Page<[Item]> = try await service.get(reset ? path : (next ?? path))
            let nextPath = try page.next.map(service.nextPath)
            guard revision == loadRevision else { return }
            if reset { items = page.results } else {
                items += page.results.filter { item in !items.contains { $0.id == item.id } }
            }
            next = nextPath; loaded = true
        } catch {
            guard revision == loadRevision, !Task.isCancelled else { return }
            retryReset = reset
            self.error = learningError(error)
        }
    }
}

struct SubjectView: View {
    let model: LearnModel
    let subject: Subject
    @State private var availableRecalls = 0
    private var service: KnowledgeService { model.service }
    var body: some View {
        APIList(service: service, path: "subjects/\(subject.id)/topics/", title: subject.title) { (topic: Topic) in
            NavigationLink(topic.title) {
                TopicView(model: model, topic: topic)
            }
        }.toolbar { ToolbarItem(placement: .secondaryAction) {
            PracticeSessionButton("Practice subject") { PracticeSessionView(auth: service.auth, target: .subject(subject.id)) }
        }; ToolbarItem(placement: .secondaryAction) {
            PracticeSessionButton("Recall due concepts") {
                PracticeSessionView(auth: service.auth, launch: .recall(.subject(subject.id)))
            }
            .disabled(availableRecalls == 0)
        } }
        // Counted here because a closed overflow menu does not run its items' tasks.
        .task {
            while !Task.isCancelled {
                await refreshAvailableRecalls()
                do { try await Task.sleep(for: .seconds(30)) } catch { return }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .revioLearningChanged)) { _ in
            Task { await refreshAvailableRecalls() }
        }
    }

    private func refreshAvailableRecalls() async {
        do {
            let summary = try await RecallService(auth: service.auth).summary(subject: subject.id)
            if service.auth.hasSession && !Task.isCancelled { availableRecalls = summary.available_now_count }
        } catch {
            if !Task.isCancelled { availableRecalls = 0 }
        }
    }
}
struct TopicView: View {
    let model: LearnModel
    let topic: Topic
    private var service: KnowledgeService { model.service }
    var body: some View {
        APIList(service: service, path: "topics/\(topic.id)/concepts/", title: topic.title) { (concept: Concept) in
            NavigationLink(concept.title) { ConceptView(concept: concept, model: model) }
        }.toolbar { ToolbarItem(placement: .secondaryAction) {
            PracticeSessionButton("Practice topic") { PracticeSessionView(auth: service.auth, target: .topic(topic.id)) }
        } }
    }
}
struct ConceptView: View {
    @Environment(\.dismiss) private var dismiss
    let concept: Concept
    let model: LearnModel
    @State private var detail: Concept?
    @State private var error: String?
    @State private var confirmingDelete = false
    @State private var deleting = false
    @State private var deleteError: String?

    private var title: String { (detail ?? concept).title }

    var body: some View {
        List {
            if let deleteError {
                Text(deleteError).foregroundStyle(RevioDesign.Colors.error)
            }
            Text((detail ?? concept).explanation).textSelection(.enabled)
            PracticeSessionButton("Practice Concept") {
                PracticeSessionView(auth: model.service.auth, target: .concept(concept.id))
            }.disabled(deleting)
            ConceptRecallSection(conceptID: concept.id, auth: model.service.auth)
                .disabled(deleting)
            if let error { Text(error); Button("Retry") { Task { await load() } } }
        }
        .navigationTitle(title)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if deleting {
                    ProgressView().accessibilityLabel("Deleting concept")
                } else {
                    Menu {
                        Button("Delete concept", systemImage: "trash", role: .destructive) {
                            confirmingDelete = true
                        }
                    } label: {
                        Label("Concept options", systemImage: "ellipsis.circle")
                            .labelStyle(.iconOnly)
                    }
                }
            }
        }
        .alert("Delete concept?", isPresented: $confirmingDelete) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) { Task { await deleteConcept() } }
        } message: {
            Text("“\(title)” and its exercises will be permanently deleted. Upcoming reviews will be removed from your schedule. Past reviews will stay in your session history.")
        }
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        do { detail = try await model.service.get("concepts/\(concept.id)/"); error = nil }
        catch { self.error = learningError(error) }
    }

    private func deleteConcept() async {
        guard !deleting else { return }
        deleting = true
        deleteError = nil
        defer { deleting = false }
        do {
            try await model.deleteConcept(concept.id)
            dismiss()
        } catch let error as URLError where error.code == .timedOut {
            deleteError = "Deleting the concept timed out. Please try again."
        } catch {
            deleteError = learningError(error)
        }
    }
}
