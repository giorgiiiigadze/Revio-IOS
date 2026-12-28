import Foundation

enum PracticeTarget: Equatable {
    case source(UUID), subject(UUID), topic(UUID), concept(UUID)
    /// Only this exercise. It earns XP but does not count for the streak.
    case exercise(UUID)
    var scope: String {
        switch self { case .source: return "source"; case .subject: return "subject"; case .topic: return "topic"; case .concept: return "concept"; case .exercise: return "exercise" }
    }
    var id: UUID { switch self { case .source(let id), .subject(let id), .topic(let id), .concept(let id), .exercise(let id): return id } }
    var path: String? {
        switch self {
        case .source(let id): return "sources/\(id.uuidString.lowercased())/exercises/"
        case .subject, .topic, .exercise: return nil
        case .concept(let id): return "concepts/\(id.uuidString.lowercased())/exercises/"
        }
    }
}
