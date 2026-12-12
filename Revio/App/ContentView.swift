import SwiftUI

struct ContentView: View {
    private enum LaunchState: Equatable {
        case restoring
        case loadingHome
        case failed(String)
        case ready
    }

    @AppStorage("apiBaseURL") private var savedServer = ""

    private var server: String {
        if let configured = Bundle.main.object(forInfoDictionaryKey: "RevioAPIOrigin") as? String,
           Self.originURL(configured) != nil {
            return configured
        }
        if Self.originURL(savedServer) != nil { return savedServer }
        return "http://localhost:8000"
    }

    @State private var service: AuthService?
    @State private var launchState = LaunchState.restoring
    @State private var user: AuthUser?
    @State private var homeModel: ExerciseHomeModel?
    @State private var hasLaidOutHome = false
    @State private var email = ""
    @State private var password = ""
    @State private var firstName = ""
    @State private var lastName = ""
    @State private var registering = false
    @State private var busy = false
    @State private var message: String?
    @State private var showingProfile = false

    var body: some View {
        Group {
            if launchState != .ready {
                splashScreen
            } else if let user, let service, let homeModel {
                LearningTabs(
                    auth: service,
                    homeModel: homeModel,
                    firstName: user.first_name,
                    showProfile: { showingProfile = true }
                )
                    .id("\(service.baseURL.absoluteString)-\(user.id)")
                    .onGeometryChange(for: Bool.self) { geometry in
                        geometry.size.width > 0 && geometry.size.height > 0
                    } action: { hasLayout in
                        if hasLayout { hasLaidOutHome = true }
                    }
                    .transaction { transaction in
                        if !hasLaidOutHome { transaction.disablesAnimations = true }
                    }
                    .allowsHitTesting(hasLaidOutHome)
                    .accessibilityHidden(!hasLaidOutHome)
                    .overlay {
                        if !hasLaidOutHome { splashScreen }
                    }
                    .sheet(isPresented: $showingProfile) {
                        NavigationStack {
                            Form {
                                Section("Account") { Text(user.email).textSelection(.enabled) }
                                Section("Session") {
                                    Button("Check session") { perform { self.user = try await api().me(); message = "Authenticated profile request succeeded." } }
                                    Button("Refresh token") { perform { try await api().refresh(); self.user = try await api().me(); message = "Token refresh succeeded." } }
                                    Button("Sign out", role: .destructive) {
                                        perform {
                                            try await api().logout()
                                            showingProfile = false; self.user = nil; self.homeModel = nil; message = nil
                                        }
                                    }
                                }
                                if let message { Section { Text(message).font(.footnote) } }
                                if busy { ProgressView() }
                            }
                            .disabled(busy)
                            .navigationTitle("Profile")
                            .toolbar {
                                ToolbarItem(placement: .confirmationAction) {
                                    Button("Done") { showingProfile = false }
                                }
                            }
                        }
                    }
            } else {
                NavigationStack {
                    Group {
                        if registering {
                            RegisterView(email: $email, password: $password, firstName: $firstName,
                                         lastName: $lastName, busy: busy, message: message,
                                         register: register, signIn: { registering = false; message = nil })
                        } else {
                            SignInView(email: $email, password: $password, busy: busy, message: $message,
                                       signIn: signIn, signUp: { registering = true; message = nil })
                        }
                    }
                }
            }
        }
        .onChange(of: service?.hasSession) { _, hasSession in
            if hasSession == false {
                showingProfile = false
                user = nil
                homeModel = nil
            }
        }
        .disabled(busy && (registering || user != nil))
        .task(id: launchState) {
            guard launchState == .restoring else { return }
            await restoreSession()
        }
    }

    private var splashScreen: some View {
        VStack(spacing: RevioDesign.Spacing.large) {
            Text("Revio")
                .font(RevioDesign.Typography.authTitle)
                .accessibilityAddTraits(.isHeader)

            if case let .failed(reason) = launchState {
                Text(reason)
                    .foregroundStyle(RevioDesign.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                Button("Try again") { launchState = .restoring }
                    .buttonStyle(RevioPrimaryButtonStyle(font: RevioDesign.Typography.authAction))
            } else {
                ProgressView()
                    .accessibilityLabel("Loading Revio")
            }
        }
        .padding(RevioDesign.Spacing.large)
        .frame(maxWidth: RevioDesign.Size.contentMaxWidth)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { RevioDesign.Colors.background.ignoresSafeArea() }
    }

    private func restoreSession() async {
        do {
            let service = try api()
            if service.hasSession {
                do {
                    let user = try await service.me()
                    try await preloadHome(for: user, using: service)
                } catch let error as APIError where error.status == 401 {
                    try Task.checkCancellation()
                    // A 401 here means refresh failed or the refreshed token was rejected.
                    if service.hasSession { service.clear() }
                }
            }
            try Task.checkCancellation()
            launchState = .ready
        } catch {
            guard !Task.isCancelled else { return }
            if service?.hasSession == false {
                launchState = .ready
            } else {
                launchState = .failed(error.localizedDescription)
            }
        }
    }

    private func preloadHome(for user: AuthUser, using service: AuthService) async throws {
        let homeModel = ExerciseHomeModel(auth: service)
        await homeModel.refreshAll()
        try Task.checkCancellation()
        guard service.hasSession else { return }
        hasLaidOutHome = false
        self.homeModel = homeModel
        self.user = user
    }

    private func register() {
        perform {
            let service = try api()
            let address = email.trimmingCharacters(in: .whitespacesAndNewlines)
            try await service.register(email: address, password: password,
                                       firstName: firstName, lastName: lastName)
            registering = false
            password = ""
            message = "Account created. Sign in to continue."
        }
    }

    private func signIn() {
        perform {
            let service = try api()
            try await service.login(email: email.trimmingCharacters(in: .whitespacesAndNewlines), password: password)
            launchState = .loadingHome
            defer { launchState = .ready }
            let user = try await service.me()
            password = ""
            try await preloadHome(for: user, using: service)
        }
    }

    private static func originURL(_ value: String) -> URL? {
        let address = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: address), ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
              url.host != nil, url.user == nil, url.password == nil, url.query == nil, url.fragment == nil,
              url.path.isEmpty || url.path == "/" else { return nil }
        return url
    }

    private func api() throws -> AuthService {
        guard let url = Self.originURL(server) else {
            throw APIError(status: 0, message: "Enter a valid Revio server address.")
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
