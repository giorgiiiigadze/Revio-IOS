import SwiftUI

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
