import Foundation
import Security
import Observation

struct AuthUser: Decodable {
    let id: Int
    let email: String
    let first_name: String
    let last_name: String
    let date_joined: Date?

    var fullName: String {
        [first_name, last_name]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}

struct AuthTokens: Codable {
    let access: String
    let refresh: String
}

struct APIError: LocalizedError {
    let status: Int
    let message: String
    var errorDescription: String? { message }
}

@MainActor
@Observable
final class AuthService {
    let baseURL: URL
    private var tokens: AuthTokens?
    private var sessionRevision = 0
    // Shared across all learning screens to serialize session creation per scope.
    var practiceCreationKeys = Set<String>()
    var uncertainPracticeScopes = Set<String>()
    var pendingRecallRequests: [String: UUID] = [:]
    private let account: String
    private var refreshTask: Task<Void, Error>?
    private let session: URLSession

    #if DEBUG
    private var previewResponse: ((String, String, [String: Any]?) throws -> Data)?

    init(previewResponse: @escaping (String, String, [String: Any]?) throws -> Data) {
        baseURL = URL(string: "https://preview.invalid")!
        account = baseURL.absoluteString
        session = .shared
        self.previewResponse = previewResponse
    }
    #endif

    init(baseURL: URL, session: URLSession = .shared) {
        self.session = session
        self.baseURL = baseURL
        account = baseURL.absoluteString
        if let data = Self.read(account: account) {
            tokens = try? JSONDecoder().decode(AuthTokens.self, from: data)
        }
    }

    var hasSession: Bool {
        #if DEBUG
        if previewResponse != nil { return true }
        #endif
        return tokens != nil
    }

    func register(email: String, password: String, firstName: String, lastName: String) async throws {
        _ = try await request("register/", body: ["email": email, "password": password,
                                                 "first_name": firstName, "last_name": lastName])
    }

    func login(email: String, password: String) async throws {
        let data = try await request("login/", body: ["email": email, "password": password])
        try save(JSONDecoder().decode(AuthTokens.self, from: data))
    }

    func me() async throws -> AuthUser {
        do {
            return try await fetchUser()
        } catch let error as APIError where error.status == 401 {
            try await refresh()
            return try await fetchUser()
        }
    }

    private func fetchUser() async throws -> AuthUser {
        let data = try await request("me/", method: "GET", access: tokens?.access)
        return try LearningJSON.decoder().decode(AuthUser.self, from: data)
    }

    func refresh() async throws {
        if let refreshTask { return try await refreshTask.value }
        let revision = sessionRevision
        let task = Task { try await self.rotateTokens() }
        refreshTask = task
        defer { if sessionRevision == revision { refreshTask = nil } }
        try await task.value
    }

    private func rotateTokens() async throws {
        guard let tokens else { throw APIError(status: 401, message: "Please sign in.") }
        do {
            let data = try await request("token/refresh/", body: ["refresh": tokens.refresh])
            try save(JSONDecoder().decode(AuthTokens.self, from: data))
        } catch let error as APIError where error.status == 401 || error.status == 400 {
            clear()
            throw error
        }
    }

    func logout() async throws {
        let previous = tokens
        clear()
        guard let previous else { return }
        // Revocation runs separately so an unreachable server cannot delay local sign-out.
        Task {
            var revocation = previous
            if let data = try? await request("token/refresh/", body: ["refresh": previous.refresh]),
               let rotated = try? JSONDecoder().decode(AuthTokens.self, from: data) {
                revocation = rotated
            }
            _ = try? await request("logout/", body: ["refresh": revocation.refresh], access: revocation.access)
        }
    }

    func clear() {
        sessionRevision += 1
        refreshTask?.cancel()
        refreshTask = nil
        tokens = nil
        practiceCreationKeys = []; uncertainPracticeScopes = []; pendingRecallRequests = [:]
        SecItemDelete(Self.query(account: account) as CFDictionary)
        NotificationCenter.default.post(name: .revioSessionCleared, object: self)
    }

    func authenticatedData(_ path: String, method: String = "GET", body: [String: Any]? = nil,
                           timeout: TimeInterval = 30) async throws -> Data {
        #if DEBUG
        if let previewResponse { return try previewResponse(path, method, body) }
        #endif
        let previousAccess = tokens?.access
        guard previousAccess != nil else { throw APIError(status: 401, message: "Please sign in.") }
        do {
            return try await request(path, method: method, body: body, access: previousAccess, apiRoot: true, timeout: timeout)
        } catch let error as APIError where error.status == 401 {
            if tokens?.access == previousAccess { try await refresh() }
            do {
                return try await request(path, method: method, body: body, access: tokens?.access, apiRoot: true, timeout: timeout)
            } catch let error as APIError where error.status == 401 {
                clear()
                throw error
            }
        }
    }

    private func request(_ path: String, method: String = "POST", body: [String: Any]? = nil,
                         access: String? = nil, apiRoot: Bool = false, timeout: TimeInterval = 20) async throws -> Data {
        var request = URLRequest(url: URL(string: (apiRoot ? "api/" : "api/auth/") + path, relativeTo: baseURL.appendingPathComponent("/"))!)
        request.httpMethod = method
        request.timeoutInterval = timeout
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        if let access { request.setValue("Bearer \(access)", forHTTPHeaderField: "Authorization") }
        if apiRoot { request.setValue("2", forHTTPHeaderField: "X-Revio-Exercise-Formats") }
        let revision = sessionRevision
        let (data, response) = try await session.data(for: request)
        guard revision == sessionRevision else { throw CancellationError() }
        try Task.checkCancellation()
        guard let response = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        guard (200..<300).contains(response.statusCode) else {
            let json = try? JSONSerialization.jsonObject(with: data)
            let message = response.statusCode >= 500 ? "The server is unavailable. Please try again later."
                : response.statusCode == 429 ? "Too many requests. Please wait before trying again."
                : (Self.errorText(json) ?? "The request could not be completed.")
            throw APIError(status: response.statusCode, message: message)
        }
        return data
    }

    private static func errorText(_ value: Any?) -> String? {
        if let text = value as? String { return text }
        if let list = value as? [Any] { return list.compactMap { errorText($0) }.joined(separator: "\n") }
        if let fields = value as? [String: Any] {
            return fields.keys.sorted().compactMap { key in
                errorText(fields[key]).map { key == "detail" ? $0 : "\(key): \($0)" }
            }.joined(separator: "\n")
        }
        return nil
    }

    private func save(_ value: AuthTokens) throws {
        let data = try JSONEncoder().encode(value)
        let query = Self.query(account: account)
        var status = SecItemUpdate(query as CFDictionary, [kSecValueData: data] as CFDictionary)
        if status == errSecItemNotFound {
            var item = query
            item[kSecValueData] = data
            item[kSecAttrAccessible] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            status = SecItemAdd(item as CFDictionary, nil)
        }
        guard status == errSecSuccess else {
            clear()
            throw APIError(status: 0, message: "Could not securely save the session (\(status)).")
        }
        tokens = value
    }

    private static func query(account: String) -> [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: "Revio.Authentication", kSecAttrAccount: account]
    }

    private static func read(account: String) -> Data? {
        var query = query(account: account)
        query[kSecReturnData] = true
        query[kSecMatchLimit] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }
}

extension Notification.Name {
    static let revioSessionCleared = Notification.Name("Revio.SessionCleared")
}
