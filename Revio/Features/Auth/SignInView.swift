import SwiftUI

struct SignInView: View {
    @Environment(MascotLaunch.self) private var launch: MascotLaunch?
    @Environment(\.colorScheme) private var colorScheme

    @Binding var email: String
    @Binding var password: String
    let busy: Bool
    @Binding var message: String?
    let signIn: () -> Void
    let signUp: () -> Void

    private enum Field { case email, password }
    @FocusState private var focusedField: Field?
    @State private var showingPasswordHelp = false
    @State private var requestedInitialFocus = false

    private var canSignIn: Bool {
        !busy && !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !password.isEmpty
    }

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                content
                    .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
        }
        .safeAreaInset(edge: .bottom, spacing: RevioDesign.Spacing.authFooter) {
            signUpFooter
        }
        .padding(.horizontal)
        .padding(.vertical, RevioDesign.Spacing.small)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            RevioDesign.Colors.background
                .ignoresSafeArea()
                .onTapGesture { focusedField = nil }
        }
        .foregroundStyle(RevioDesign.Colors.textPrimary)
        .toolbar {
            ToolbarItem(placement: .principal) {
                MascotDestination(size: 40)
            }
        }
        .onChange(of: launch?.isVisible) { _, visible in
            if visible == false { focusEmailOnEntry() }
        }
        .onAppear { focusEmailOnEntry() }
        .onChange(of: busy) { _, isBusy in
            if !isBusy { focusEmailOnEntry() }
        }
        .alert("Sign in", isPresented: Binding(
            get: { message != nil },
            set: { if !$0 { message = nil } }
        )) {
            Button("OK", role: .cancel) { message = nil }
        } message: {
            Text(message ?? "")
        }
        .alert("Password recovery", isPresented: $showingPasswordHelp) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Password recovery isn’t available yet.")
        }
    }

    private var content: some View {
        VStack(spacing: RevioDesign.Spacing.medium) {
            // Main sign in text
            Text("Sign In")
                .font(RevioDesign.Typography.authTitle)
                .padding(.bottom, RevioDesign.Spacing.authTitleBottom)
                .accessibilityAddTraits(.isHeader)

            // Oauth Buttons
            AuthProviderOptions()

            // The textfields itself
            VStack(spacing: RevioDesign.Spacing.small) {
                TextField("Email", text: editable($email))
                    .keyboardType(.emailAddress)
                    .textContentType(.username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focusedField, equals: .email)
                    .submitLabel(.next)
                    .onSubmit { if !busy { focusedField = .password } }
                    .modifier(RevioInputStyle(focused: focusedField == .email))
                    .accessibilityLabel("Email")

                SecureField("Password", text: editable($password))
                    .textContentType(.password)
                    .focused($focusedField, equals: .password)
                    .submitLabel(.go)
                    .onSubmit { submit() }
                    .modifier(RevioInputStyle(focused: focusedField == .password))
                    .accessibilityLabel("Password")
                
                // Main Button
                Button(action: submit) {
                    Text("Sign in")
                        .opacity(busy ? 0 : 1)
                        .overlay {
                            if busy { ProgressView().controlSize(.small) }
                        }
                        .accessibilityLabel(busy ? "Signing in" : "Sign in")
                }
                .buttonStyle(RevioPrimaryButtonStyle(
                    font: RevioDesign.Typography.authAction,
                    face: colorScheme == .light ? Color(white: 28.0 / 255.0) : RevioDesign.Colors.action,
                    edge: colorScheme == .light ? Color(white: 157.0 / 255.0) : RevioDesign.Colors.actionEdge,
                    foreground: colorScheme == .light ? .white : RevioDesign.Colors.onAction
                ))
                .disabled(!canSignIn)
            }

            Button("Forgot password?") {
                focusedField = nil
                showingPasswordHelp = true
            }
            .font(RevioDesign.Typography.authLink)
            .foregroundStyle(RevioDesign.Colors.textPrimary)
            .frame(minHeight: RevioDesign.Size.controlMinHeight)
            .disabled(busy)
        }
        .frame(maxWidth: RevioDesign.Size.contentMaxWidth)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var signUpFooter: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: RevioDesign.Spacing.small) { signUpPrompt }
            VStack(spacing: RevioDesign.Spacing.small) { signUpPrompt }
        }
        .frame(maxWidth: RevioDesign.Size.contentMaxWidth)
    }

    @ViewBuilder private var signUpPrompt: some View {
        Text("No account yet?")
            .font(RevioDesign.Typography.authPrompt)
            .foregroundStyle(RevioDesign.Colors.textSecondary)
        Button {
            focusedField = nil
            signUp()
        } label: {
            Text("Sign Up")
                .underline()
        }
        .disabled(busy)
        .font(RevioDesign.Typography.authAction)
        .foregroundStyle(RevioDesign.Colors.textPrimary)
        .frame(minHeight: RevioDesign.Size.controlMinHeight)
    }

    private func focusEmailOnEntry() {
        guard launch?.isVisible != true, !busy, !requestedInitialFocus else { return }
        requestedInitialFocus = true
        focusedField = .email
    }

    private func editable(_ value: Binding<String>) -> Binding<String> {
        Binding(
            get: { value.wrappedValue },
            set: { newValue in
                guard !busy else { return }
                value.wrappedValue = newValue
            }
        )
    }

    private func submit() {
        guard canSignIn else { return }
        signIn()
    }
}

#Preview("Sign in") {
    NavigationStack {
        SignInView(email: .constant(""), password: .constant(""), busy: false,
                   message: .constant(nil), signIn: {}, signUp: {})
    }
    .preferredColorScheme(.dark)
}
