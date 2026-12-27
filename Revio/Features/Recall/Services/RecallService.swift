import Foundation

@MainActor
struct RecallService {
    let auth: AuthService
    private var api: PracticeService { PracticeService(auth: auth) }
    static func day(_ date: Date, timezone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timezone; formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
    func query(subject: UUID? = nil, start: Date? = nil, end: Date? = nil, timezone: TimeZone = .current) -> String {
        var c = URLComponents()
        c.queryItems = [URLQueryItem(name: "timezone", value: timezone.identifier)]
        if let subject { c.queryItems?.append(URLQueryItem(name: "subject_id", value: subject.uuidString)) }
        if let start, let end {
            c.queryItems?.append(URLQueryItem(name: "start_date", value: Self.day(start, timezone: timezone)))
            c.queryItems?.append(URLQueryItem(name: "end_date", value: Self.day(end, timezone: timezone)))
        }
        return "?" + (c.percentEncodedQuery ?? "")
    }
    func subjects() async throws -> [Subject] { try await api.pages("subjects/") }
    func completedSessions() async throws -> [CompletedSession] { try await api.pages("practice/sessions/?status=completed") }
    private func abandonedSessions() async throws -> [CompletedSession] { try await api.pages("practice/sessions/?status=abandoned") }
    /// XP from every finished session. Sessions ended early keep the XP their answers earned.
    func xpTotal() async throws -> Int {
        async let completed = completedSessions()
        async let abandoned = abandonedSessions()
        return try await (completed + abandoned).reduce(0) { $0 + $1.xp }
    }
    func summary(subject: UUID? = nil) async throws -> RecallSummary { try await api.read("recalls/summary/" + query(subject: subject)) }
    func due(subject: UUID? = nil) async throws -> [RecallState] { try await api.pages("recalls/due/" + query(subject: subject)) }
    func upcoming(subject: UUID? = nil, start: Date? = nil, end: Date? = nil) async throws -> [RecallState] {
        try await api.pages("recalls/upcoming/" + query(subject: subject, start: start, end: end))
    }
    func schedule(start: Date, end: Date, subject: UUID? = nil) async throws -> RecallCalendar {
        try await api.read("recalls/schedule/" + query(subject: subject, start: start, end: end))
    }
    func concept(_ id: UUID) async throws -> ConceptRecall { try await api.read("concepts/\(id.uuidString.lowercased())/recall/") }
    func history(_ id: UUID) async throws -> [RecallReview] { try await api.pages("concepts/\(id.uuidString.lowercased())/recall/history/") }
    func create(_ scope: RecallScope, request: UUID) async throws -> PracticeSession {
        var body: [String: Any] = ["request_id": request.uuidString, "scope_type": "all"]
        switch scope {
        case .all: break
        case .subject(let id): body["scope_type"] = "subject"; body["scope_id"] = id.uuidString
        case .concept(let id): body["scope_type"] = "concept"; body["scope_id"] = id.uuidString
        }
        return try await api.post("recalls/sessions/", body)
    }
}
