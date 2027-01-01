import Foundation

/// The descriptions placed on the cards of a matching exercise, with an empty entry for every empty card.
enum MatchingAnswer {
    /// Puts a description on a card, or takes it off when there is none. A description that is already there
    /// goes to where the new one came from.
    static func placing(_ id: String, on card: Int?, in answer: [String]) -> [String] {
        var answer = answer
        let origin = answer.firstIndex(of: id)
        if let origin { answer[origin] = "" }
        guard let card, answer.indices.contains(card) else { return answer }
        if let origin { answer[origin] = answer[card] }
        answer[card] = id
        return answer
    }
}
