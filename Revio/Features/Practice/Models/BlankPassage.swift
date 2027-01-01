import Foundation

/// A text with several blanks, cut up so that it can wrap around them.
enum BlankPassage {
    enum Part: Equatable {
        case text(String), blank(Int)
    }

    /// Words and blanks in reading order. Parts without a space between them share a unit, so a comma
    /// never starts a new line.
    static func units(_ segments: [String]) -> [[Part]] {
        var units: [[Part]] = []
        var startsUnit = true
        func add(_ part: Part) {
            if startsUnit || units.isEmpty { units.append([part]) } else { units[units.count - 1].append(part) }
            startsUnit = false
        }
        for (index, segment) in segments.enumerated() {
            if index > 0 { add(.blank(index - 1)) }
            if segment.first?.isWhitespace == true { startsUnit = true }
            for word in segment.split(whereSeparator: \.isWhitespace) {
                add(.text(String(word)))
                startsUnit = true
            }
            if let last = segment.last { startsUnit = last.isWhitespace }
        }
        return units
    }

    /// The blank that is filled next: the first empty one after `blank`, or else the first empty one.
    static func nextEmpty(after blank: Int, in answer: [String]) -> Int? {
        answer.indices.first { $0 > blank && answer[$0].isEmpty } ?? answer.firstIndex(of: "")
    }
}
