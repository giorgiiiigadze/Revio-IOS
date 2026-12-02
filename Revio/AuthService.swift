import Foundation
import Security

struct AuthUser: Decodable {
    let id: Int
    let email: String
    let first_name: String
    let last_name: String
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
final class AuthService {
    let baseURL: URL
    private var tokens: AuthTokens?
    private let account: String

    init(baseURL: URL) {
        self.baseURL = baseURL
        account = baseURL.absoluteString
        if let data = Self.read(account: account) {
            tokens = try? JSONDecoder().decode(AuthTokens.self, from: data)
        }
    }

    var hasSession: Bool { tokens != nil }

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
        return try JSONDecoder().decode(AuthUser.self, from: data)
    }

    // The UI serializes all session operations, including rotating refresh tokens.
    func refresh() async throws {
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
        // Refresh before logout so the server receives a valid access token and current refresh token.
        try await refresh()
        guard let tokens else { return }
        _ = try await request("logout/", body: ["refresh": tokens.refresh], access: tokens.access)
        clear()
    }

    func clear() {
        tokens = nil
        SecItemDelete(Self.query(account: account) as CFDictionary)
    }

    private func request(_ path: String, method: String = "POST", body: [String: String]? = nil,
                         access: String? = nil) async throws -> Data {
        var request = URLRequest(url: baseURL.appendingPathComponent("api/auth/" + path))
        request.httpMethod = method
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.httpBody = try JSONEncoder().encode(body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        if let access { request.setValue("Bearer \(access)", forHTTPHeaderField: "Authorization") }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let response = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        guard (200..<300).contains(response.statusCode) else {
            let json = try? JSONSerialization.jsonObject(with: data)
            let message = Self.errorText(json) ?? "Server returned HTTP \(response.statusCode)."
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
