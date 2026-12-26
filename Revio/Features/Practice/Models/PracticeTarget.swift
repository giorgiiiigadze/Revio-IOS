import Foundation

enum PracticeTarget: Equatable {
    case source(UUID), subject(UUID), topic(UUID), concept(UUID)
    var scope: String {
        switch self { case .source: return "source"; case .subject: return "subject"; case .topic: return "topic"; case .concept: return "concept" }
    }
    var id: UUID { switch self { case .source(let id), .subject(let id), .topic(let id), .concept(let id): return id } }
    var path: String? {
        switch self {
        case .source(let id): return "sources/\(id.uuidString.lowercased())/exercises/"
        case .subject, .topic: return nil
        case .concept(let id): return "concepts/\(id.uuidString.lowercased())/exercises/"
        }
    }
}
