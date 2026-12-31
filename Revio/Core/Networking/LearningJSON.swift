import Foundation

/// Dates stay as instants; calendar queries use local day strings separately.
enum LearningJSON {
    /// Reads times with or without fractions of a second. Far cheaper than a formatter for every date,
    /// which long histories would notice.
    private nonisolated static let timestamp = Date.ISO8601FormatStyle(includingFractionalSeconds: true)

    static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            guard let date = try? timestamp.parse(text) else {
                throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Invalid timestamp"))
            }
            return date
        }
        return decoder
    }
}
