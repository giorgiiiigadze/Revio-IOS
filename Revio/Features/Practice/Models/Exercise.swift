import Foundation

struct ExerciseOption: Codable, Identifiable, Equatable {
    let id: String
    let text: String
}
enum ExerciseContent: Equatable {
    case multipleChoice([ExerciseOption]), flashcard, fillInBlank(String), activeRecall
    /// A blank whose answer is built by tapping pieces, joined with the separator.
    case wordPieces(sentence: String, pieces: [String], separator: String)
    case matching(left: [ExerciseOption], right: [ExerciseOption])
    case ordering([ExerciseOption]), selectAll([ExerciseOption]), multiBlank([String])
    /// Several blanks that are filled by tapping words instead of typing.
    case wordTiles(segments: [String], words: [String])
    case unsupported(String), invalid

    var usesKeyboard: Bool {
        switch self {
        case .fillInBlank, .activeRecall, .multiBlank: true
        default: false
        }
    }

    var initialList: [String] {
        switch self {
        case .matching(let left, _): return Array(repeating: "", count: left.count)
        case .ordering(let items): return items.map(\.id)
        case .multiBlank(let segments), .wordTiles(let segments, _): return Array(repeating: "", count: segments.count - 1)
        default: return []
        }
    }

    func listPayload(_ values: [String]) -> [String: ExerciseAnswerValue]? {
        switch self {
        // Every item needs a description.
        case .matching(let left, let right) where values.count == left.count
            && Set(values).count == values.count && Set(values).isSubset(of: Set(right.map(\.id))):
            return ["right_ids": .list(values)]
        case .ordering(let items) where values.count == items.count && Set(values) == Set(items.map(\.id)):
            return ["item_ids": .list(values)]
        case .selectAll(let options) where !values.isEmpty && Set(values).count == values.count
            && Set(values).isSubset(of: Set(options.map(\.id))):
            return ["option_ids": .list(values)]
        case .multiBlank(let segments) where values.count == segments.count - 1
            && values.contains(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }):
            return ["texts": .list(values)]
        // Graded like typed answers, but every blank needs a word.
        case .wordTiles(let segments, let words) where values.count == segments.count - 1
            && Set(values).count == values.count && Set(values).isSubset(of: Set(words)):
            return ["texts": .list(values)]
        // Graded like a typed answer.
        case .wordPieces(_, let pieces, let separator) where !values.isEmpty
            && Set(values).count == values.count && Set(values).isSubset(of: Set(pieces)):
            return ["text": .text(values.joined(separator: separator))]
        default: return nil
        }
    }
}
struct Exercise: Decodable, Identifiable {
    let id: UUID
    let concept_id: UUID
    let exercise_type: String
    let question: String
    let difficulty: String
    let content: ExerciseContent
    /// False for an instruction such as "Complete the sentence.", which cannot be answered without the sentence.
    var asksQuestion: Bool { question.trimmingCharacters(in: .whitespacesAndNewlines).hasSuffix("?") }
    enum CodingKeys: String, CodingKey { case id, concept_id, exercise_type, question, difficulty, content }
    private struct Choice: Decodable { let options: [ExerciseOption] }
    private struct Blank: Decodable { let sentence: String }
    private struct Pieces: Decodable { let pieces: [String]; let piece_separator: String }
    private struct Pairs: Decodable { let left: [ExerciseOption]; let right: [ExerciseOption] }
    private struct Order: Decodable { let items: [ExerciseOption] }
    private struct Segments: Decodable { let segments: [String] }
    private struct Words: Decodable { let words: [String] }

    private static func valid(_ options: [ExerciseOption], count: ClosedRange<Int>) -> Bool {
        count.contains(options.count) && Set(options.map(\.id)).count == options.count
            && options.allSatisfy { !$0.id.isEmpty && !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        concept_id = try c.decode(UUID.self, forKey: .concept_id)
        exercise_type = try c.decode(String.self, forKey: .exercise_type)
        question = try c.decode(String.self, forKey: .question)
        difficulty = try c.decode(String.self, forKey: .difficulty)
        guard !question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { content = .invalid; return }
        switch exercise_type {
        case "multiple_choice", "select_all":
            if let value = try? c.decode(Choice.self, forKey: .content), Self.valid(value.options, count: 4...4) {
                content = exercise_type == "select_all" ? .selectAll(value.options) : .multipleChoice(value.options)
            } else { content = .invalid }
        case "matching":
            if let value = try? c.decode(Pairs.self, forKey: .content),
               Self.valid(value.left, count: 3...5), Self.valid(value.right, count: value.left.count...value.left.count) {
                content = .matching(left: value.left, right: value.right)
            } else { content = .invalid }
        case "ordering":
            if let value = try? c.decode(Order.self, forKey: .content), Self.valid(value.items, count: 3...6) {
                content = .ordering(value.items)
            } else { content = .invalid }
        case "multi_blank":
            if let value = try? c.decode(Segments.self, forKey: .content), (3...5).contains(value.segments.count) {
                // Without enough usable words, the learner types the answers.
                if let bank = try? c.decode(Words.self, forKey: .content), bank.words.count >= value.segments.count - 1,
                   Set(bank.words).count == bank.words.count,
                   bank.words.allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
                    content = .wordTiles(segments: value.segments, words: bank.words)
                } else { content = .multiBlank(value.segments) }
            } else { content = .invalid }
        case "fill_in_blank":
            if let value = try? c.decode(Blank.self, forKey: .content), value.sentence.components(separatedBy: "{{blank}}").count == 2 {
                // Without usable pieces, the learner types the answer.
                if let bank = try? c.decode(Pieces.self, forKey: .content), bank.pieces.count > 1,
                   Set(bank.pieces).count == bank.pieces.count,
                   bank.pieces.allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
                    content = .wordPieces(sentence: value.sentence, pieces: bank.pieces, separator: bank.piece_separator)
                } else { content = .fillInBlank(value.sentence) }
            } else { content = .invalid }
        case "flashcard", "active_recall":
            if let object = try? c.decode([String: String].self, forKey: .content), object.isEmpty {
                content = exercise_type == "flashcard" ? .flashcard : .activeRecall
            } else { content = .invalid }
        default: content = .unsupported(exercise_type)
        }
    }
}
