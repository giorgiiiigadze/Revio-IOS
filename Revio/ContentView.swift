import SwiftUI

struct ContentView: View {
    @AppStorage("apiBaseURL") private var server = "http://localhost:8000"
    @State private var service: AuthService?
    @State private var user: AuthUser?
    @State private var email = ""
    @State private var password = ""
    @State private var firstName = ""
    @State private var lastName = ""
    @State private var registering = false
    @State private var busy = false
    @State private var message: String?

    var body: some View {
        Group {
            if let user {
                TabView {
                    Text("Home").tabItem { Label("Home", systemImage: "house") }
                    Text("Library").tabItem { Label("Library", systemImage: "books.vertical") }
                    Text("Practice").tabItem { Label("Practice", systemImage: "pencil.and.outline") }
                    Text("Profile").tabItem { Label("Profile", systemImage: "person.crop.circle") }
                }
                .safeAreaInset(edge: .top) {
                    VStack {
                        Text(user.email)
                        HStack {
                            Button("Check session") { perform { self.user = try await api().me(); message = "Authenticated profile request succeeded." } }
                            Button("Refresh token") { perform { try await api().refresh(); self.user = try await api().me(); message = "Token refresh succeeded." } }
                            Button("Sign out") { perform { try await api().logout(); self.user = nil; message = nil } }
                        }
                        if let message { Text(message).font(.footnote) }
                        if busy { ProgressView() }
                    }.padding()
                }
            } else {
                NavigationStack {
                    Form {
                        Section("Test server") {
                            TextField("Server URL", text: $server)
                                .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                            Text("Simulator: http://localhost:8000. On iPhone, use your Mac’s local network address.").font(.footnote)
                        }
                        Section(registering ? "Create account" : "Sign in") {
                            TextField("Email", text: $email)
                                .keyboardType(.emailAddress).textContentType(.username)
                                .textInputAutocapitalization(.never).autocorrectionDisabled()
                            SecureField("Password", text: $password)
                                .textContentType(registering ? .newPassword : .password)
                            if registering {
                                TextField("First name (optional)", text: $firstName)
                                TextField("Last name (optional)", text: $lastName)
                            }
                            Button(registering ? "Register" : "Sign in") {
                                perform {
                                    let service = try api()
                                    let address = email.trimmingCharacters(in: .whitespacesAndNewlines)
                                    if registering {
                                        try await service.register(email: address, password: password, firstName: firstName, lastName: lastName)
                                        registering = false
                                        password = ""
                                        message = "Account created. Sign in to test authentication."
                                    } else {
                                        try await service.login(email: address, password: password)
                                        self.user = try await service.me()
                                        password = ""
                                    }
                                }
                            }.disabled(email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || password.isEmpty)
                            Button(registering ? "Already have an account? Sign in" : "Create an account") {
                                registering.toggle(); message = nil
                            }
                        }
                        if busy { ProgressView() }
                        if let message { Section { Text(message) } }
                    }
                    .navigationTitle("Revio Auth Test")
                }
            }
        }
        .disabled(busy)
        .task {
            perform {
                let service = try api()
                if service.hasSession { self.user = try await service.me() }
            }
        }
    }

    private func api() throws -> AuthService {
        let address = server.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: address), ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
              url.host != nil, url.user == nil, url.password == nil, url.query == nil, url.fragment == nil,
              url.path.isEmpty || url.path == "/" else {
            throw APIError(status: 0, message: "Enter a server origin such as http://localhost:8000, without an API path.")
        }
        if let service, service.baseURL == url { return service }
        let service = AuthService(baseURL: url)
        self.service = service
        return service
    }

    private func perform(_ operation: @escaping @MainActor () async throws -> Void) {
        guard !busy else { return }
        busy = true
        message = nil
        Task { @MainActor in
            defer { busy = false }
            do { try await operation() }
            catch {
                if service?.hasSession == false { user = nil }
                message = error.localizedDescription
            }
        }
    }
}

#Preview {
    ContentView()
}
