import SwiftUI

struct LearningTabs: View {
    @Environment(\.colorScheme) private var colorScheme
    let auth: AuthService
    let homeModel: ExerciseHomeModel
    let firstName: String
    let showProfile: () -> Void
    @State private var learn: LearnModel
    init(auth: AuthService, homeModel: ExerciseHomeModel, firstName: String, showProfile: @escaping () -> Void) {
        self.auth = auth
        self.homeModel = homeModel
        self.firstName = firstName
        self.showProfile = showProfile
        _learn = State(initialValue: LearnModel(service: KnowledgeService(auth: auth)))
    }
    var body: some View {
        TabView {
            NavigationStack {
                ExerciseHomeView(model: homeModel, libraryRevision: learn.revision,
                                 firstName: firstName, showProfile: showProfile)
            }
            .tabItem { Label("Home", systemImage: "house") }
            NavigationStack { LearnView(model: learn).toolbar { profileButton } }
                .tabItem { Label("Learn", systemImage: "pencil") }
            NavigationStack {
                APIList(service: learn.service, path: "subjects/", title: "Library") { (subject: Subject) in
                    NavigationLink(subject.title) {
                        SubjectView(service: learn.service, subject: subject)
                    }
                }.id(learn.revision).toolbar { profileButton }
            }.tabItem { Label("Library", systemImage: "books.vertical") }
            NavigationStack {
                RecallScheduleView(auth: auth)
                    .toolbar {
                        profileButton
                        ToolbarItem(placement: .topBarLeading) {
                            NavigationLink("Recall overview") { RecallHomeView(auth: auth) }
                        }
                    }
            }
                .tabItem { Label("Schedule", systemImage: "calendar") }
        }
        .tint(colorScheme == .dark ? .white : .black)
    }
    @ToolbarContentBuilder private var profileButton: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button("Profile", systemImage: "person.crop.circle", action: showProfile)
                .labelStyle(.iconOnly)
        }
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
                TextEditor(text: $model.text).frame(minHeight: 160)
                    .accessibilityLabel("Educational information or learning prompt")
                Button("Generate knowledge") { Task { await model.submit() } }
                    .disabled(!model.valid || model.busy || model.source != nil)
            }.disabled(model.busy || model.source != nil)
            if model.busy {
                ProgressView(model.phase == .submitting ? "Submitting your information…" :
                    model.phase == .loading ? "Loading generated knowledge…" : "Generating your knowledge…")
            }
            if let error = model.error { Text(error).foregroundStyle(.red) }
            if let source = model.source {
                Section(source.title.isEmpty ? "Current source" : source.title) {
                    Text("Status: \(source.status.rawValue)")
                    Button("Check status") { Task { await model.recover() } }
                    if source.knowledge_generated != true && (source.status == .failed || source.status == .pending || source.status == .processing) {
                        Button("Retry processing existing source") { Task { await model.recover(retry: true) } }
                    }
                    Button("Start a new source") { model.reset() }
                }.disabled(model.busy)
            }
            if let knowledge = model.knowledge {
                KnowledgeRows(knowledge: knowledge, service: model.service)
                if let source = model.source {
                    SourcePracticeView(source: source, auth: model.service.auth) { await model.recover() }
                }
            }
            Section("Previous sources") {
                Button("View sources and recover processing") { showingSources = true }
            }
        }
        .scrollContentBackground(.hidden)
        .background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
        .navigationTitle("Learn")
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
    let service: KnowledgeService
    var body: some View {
        if knowledge.concepts.isEmpty { Text("No generated knowledge is available yet.") }
        ForEach(knowledge.subjects) { subject in
            Section(subject.title) {
                ForEach(knowledge.topics.filter { $0.subject == subject.id }) { topic in
                    DisclosureGroup(topic.title) {
                        ForEach(knowledge.concepts.filter { $0.topic == topic.id }) { concept in
                            NavigationLink(concept.title) { ConceptView(concept: concept, service: service) }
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
    var body: some View {
        List {
            ForEach(items) { item in row(item) }
            if busy { ProgressView("Loading…") }
            if loaded && items.isEmpty && error == nil { Text("Nothing here yet. Generate knowledge in Learn.") }
            if let error { Text(error).foregroundStyle(.red); Button("Retry") { Task { await load(reset: retryReset) } } }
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
        guard !busy else { return }
        busy = true; error = nil
        defer { busy = false }
        do {
            let page: Page<[Item]> = try await service.get(reset ? path : (next ?? path))
            let nextPath = try page.next.map(service.nextPath)
            if reset { items = page.results } else {
                items += page.results.filter { item in !items.contains { $0.id == item.id } }
            }
            next = nextPath; loaded = true
        } catch {
            retryReset = reset
            self.error = learningError(error)
        }
    }
}

struct SubjectView: View {
    let service: KnowledgeService
    let subject: Subject
    var body: some View {
        APIList(service: service, path: "subjects/\(subject.id)/topics/", title: subject.title) { (topic: Topic) in
            NavigationLink(topic.title) {
                TopicView(service: service, topic: topic)
            }
        }.toolbar { ToolbarItem(placement: .secondaryAction) {
            NavigationLink("Practice subject") { PracticeSessionView(auth: service.auth, target: .subject(subject.id)) }
        }; ToolbarItem(placement: .secondaryAction) {
            SubjectRecallAction(subjectID: subject.id, auth: service.auth)
        } }
    }
}
struct TopicView: View {
    let service: KnowledgeService
    let topic: Topic
    var body: some View {
        APIList(service: service, path: "topics/\(topic.id)/concepts/", title: topic.title) { (concept: Concept) in
            NavigationLink(concept.title) { ConceptView(concept: concept, service: service) }
        }.toolbar { ToolbarItem(placement: .secondaryAction) {
            NavigationLink("Practice topic") { PracticeSessionView(auth: service.auth, target: .topic(topic.id)) }
        } }
    }
}
struct ConceptView: View {
    let concept: Concept
    var service: KnowledgeService? = nil
    @State private var detail: Concept?
    @State private var error: String?
    var body: some View {
        List {
            Text((detail ?? concept).explanation).textSelection(.enabled)
            if let service {
                NavigationLink("Practice Concept") { PracticeSessionView(auth: service.auth, target: .concept(concept.id)) }
                ConceptRecallSection(conceptID: concept.id, auth: service.auth)
            }
            if let error { Text(error); Button("Retry") { Task { await load() } } }
        }.navigationTitle((detail ?? concept).title)
            .task { await load() }
            .refreshable { await load() }
    }
    private func load() async {
        guard let service else { return }
        do { detail = try await service.get("concepts/\(concept.id)/"); error = nil }
        catch { self.error = learningError(error) }
    }
}
