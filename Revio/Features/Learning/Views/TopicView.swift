import SwiftUI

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
