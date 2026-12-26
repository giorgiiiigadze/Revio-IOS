import SwiftUI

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
