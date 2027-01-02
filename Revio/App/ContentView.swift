import SwiftUI

struct ContentView: View {
    private enum LaunchState: Equatable {
        case restoring
        case loadingHome
        case failed(PageLoadFailure)
        case ready
    }

    @AppStorage("apiBaseURL") private var savedServer = ""
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false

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
    @State private var splash = MascotLaunch()
    @State private var email = ""
    @State private var password = ""
    @State private var firstName = ""
    @State private var lastName = ""
    @State private var registering = false
    @State private var busy = false
    @State private var message: String?
    #if DEBUG
    @State private var showingOnboardingPreview = false
    #endif

    var body: some View {
        ZStack {
            if case let .failed(failure) = launchState {
                ServerUnavailableView(failure: failure) {
                    splash = MascotLaunch()
                    launchState = .restoring
                }
            } else if launchState != .ready {
                Color("LaunchBlue").ignoresSafeArea()
            } else if let user, let service, let homeModel {
                LearningTabs(auth: service, homeModel: homeModel) {
                    NavigationStack {
                        ProfileView(
                            name: user.fullName,
                            email: user.email,
                            joinedYear: user.date_joined?.formatted(.dateTime.year()),
                            auth: service
                        ) {
                            Form {
                                Section("Account") { Text(user.email).textSelection(.enabled) }
                                Section("Progress") {
                                    NavigationLink("Progress and levels") { LevelProgressView(auth: service) }
                                }
                                Section("Session") {
                                    Button("Check session") { perform { self.user = try await api().me(); message = "Authenticated profile request succeeded." } }
                                    Button("Refresh token") { perform { try await api().refresh(); self.user = try await api().me(); message = "Token refresh succeeded." } }
                                    Button("Sign out", role: .destructive) {
                                        perform {
                                            try await api().logout()
                                            self.user = nil
                                            self.homeModel = nil
                                            message = nil
                                        }
                                    }
                                }
                                #if DEBUG
                                Section("Developer") {
                                    Button("View Onboarding") {
                                        showingOnboardingPreview = true
                                    }
                                }
                                #endif
                                if let message { Section { Text(message).font(.footnote) } }
                                if busy { ProgressView() }
                            }
                            .disabled(busy)
                            .navigationTitle("Account")
                            .scrollContentBackground(.hidden)
                            .background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
                        }
                    }
                    #if DEBUG
                    .fullScreenCover(isPresented: $showingOnboardingPreview) {
                        OnboardingFlowView {
                            showingOnboardingPreview = false
                        }
                        .safeAreaInset(edge: .top, alignment: .trailing, spacing: 0) {
                            Button("Close") {
                                showingOnboardingPreview = false
                            }
                            .buttonStyle(.bordered)
                            .padding(.trailing, RevioDesign.Spacing.xxLarge)
                        }
                    }
                    #endif
                }
                .id("\(service.baseURL.absoluteString)-\(user.id)")
            } else if !hasCompletedOnboarding {
                OnboardingFlowView {
                    hasCompletedOnboarding = true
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
        .environment(splash)
        .accessibilityHidden(splash.isVisible)
        .allowsHitTesting(!splash.isVisible)
        .overlay {
            if splash.isVisible {
                MascotSplashScreen(launch: splash, ready: launchState == .ready)
                    .ignoresSafeArea()
            }
        }
        .onChange(of: service?.hasSession) { _, hasSession in
            if hasSession == false {
                #if DEBUG
                showingOnboardingPreview = false
                #endif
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

    private func restoreSession() async {
        do {
            let service = try api()
            if service.hasSession {
                let user = try await service.me()
                try await prepareHome(for: user, using: service)
            } else {
                try Task.checkCancellation()
                launchState = .ready
            }
        } catch {
            handleLaunchFailure(error)
        }
    }

    private func prepareHome(for user: AuthUser, using service: AuthService) async throws {
        let model = ExerciseHomeModel(auth: service)
        await model.loadForLaunch()
        try Task.checkCancellation()
        guard service.hasSession else {
            launchState = .ready
            return
        }
        if let failure = model.error {
            splash.isVisible = false
            launchState = .failed(failure)
            return
        }
        guard model.loaded else { throw URLError(.badServerResponse) }
        self.homeModel = model
        self.user = user
        hasCompletedOnboarding = true
        // The first Home frame already contains its section, concepts, and saved progress.
        launchState = .ready
    }

    private func handleLaunchFailure(_ error: Error) {
        guard !Task.isCancelled else { return }
        if let error = error as? APIError, error.status == 401, service?.hasSession == true {
            service?.clear()
        }
        if service?.hasSession == false {
            launchState = .ready
        } else {
            splash.isVisible = false
            launchState = .failed(PageLoadFailure(error))
        }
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
            splash = MascotLaunch()
            launchState = .loadingHome
            password = ""
            do {
                let user = try await service.me()
                try await prepareHome(for: user, using: service)
            } catch {
                handleLaunchFailure(error)
            }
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
