import Foundation

enum SourceType: String, CaseIterable, Codable { case text, prompt }
enum SourceStatus: String, Codable { case pending, processing, completed, failed }
struct SourceMaterial: Decodable, Identifiable {
    let id: UUID
    let title: String
    let source_type: String
    let knowledge_generated: Bool?
    let exercise_status: String?
    let can_generate_more_exercises: Bool?
    let additional_exercises_pending: Bool?
    let error_message: String?
    let status: SourceStatus
}
struct Subject: Decodable, Identifiable {
    let id: UUID
    let title: String
    let description: String
    let illustration_key: String?
}
struct Topic: Decodable, Identifiable {
    let id: UUID
    let subject: UUID
    let title: String
    let description: String
}
struct Concept: Decodable, Identifiable {
    let id: UUID
    let topic: UUID
    let title: String
    let explanation: String
}
struct Page<T: Decodable>: Decodable {
    let count: Int
    let next: String?
    let results: T
}
struct SourceKnowledge: Decodable {
    var subjects: [Subject]
    var topics: [Topic]
    var concepts: [Concept]
}
