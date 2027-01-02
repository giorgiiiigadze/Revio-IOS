import SwiftUI

struct LearnView: View {
    @Bindable var model: LearnModel
    @State private var showingSources = false
    @State private var showsOptions = true
    private var canAddSource: Bool { !model.busy && model.source == nil }
    var body: some View {
        List {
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
        .safeAreaInset(edge: .bottom) {
            if canAddSource {
                SourceSearchBar(text: $model.text, showsOptions: $showsOptions,
                                placeholder: model.type == .text ? "Paste your note" : "What do you want to study?",
                                select: { if $0 == .note { pasteNote() } },
                                submit: { Task { await model.submit() } })
                    .padding(.horizontal, RevioDesign.Spacing.page)
                    .padding(.bottom, RevioDesign.Spacing.medium)
            }
        }
        .onAppear { if !model.valid { model.type = .prompt } }
        .onChange(of: model.text) {
            // An emptied field starts over as a question.
            if model.text.isEmpty { model.type = .prompt }
        }
        .navigationTitle("Add source")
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

    /// Fills the field with the copied text, or leaves it ready for a note when nothing is copied.
    private func pasteNote() {
        model.type = .text
        Task {
            // Reading waits for the paste permission, and for the other device when the text was copied there.
            // On the main thread that would freeze the screen.
            let note = await Task.detached { UIPasteboard.general.hasStrings ? UIPasteboard.general.string : nil }.value
            if let note { model.addCopiedNote(note) }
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
