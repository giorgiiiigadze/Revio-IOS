import SwiftUI

struct SignInView: View {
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
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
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
        .defaultFocus($focusedField, .email)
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
            Text("Sign In")
                .font(RevioDesign.Typography.authTitle)
                .padding(.bottom, RevioDesign.Spacing.authTitleBottom)
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: RevioDesign.Spacing.small) {
                HStack(spacing: RevioDesign.Spacing.medium) {
                    AuthProviderPlaceholder(provider: .google)
                    AuthProviderPlaceholder(provider: .apple)
                }
                HStack(spacing: RevioDesign.Spacing.medium) {
                    dividerLine
                    Text("OR")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(RevioDesign.Colors.textSecondary)
                        .fixedSize()
                    dividerLine
                }
            }

            VStack(spacing: RevioDesign.Spacing.small) {
                TextField("Email", text: $email)
                    .keyboardType(.emailAddress)
                    .textContentType(.username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focusedField, equals: .email)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .password }
                    .modifier(RevioInputStyle(focused: focusedField == .email))
                    .accessibilityLabel("Email")

                SecureField("Password", text: $password)
                    .textContentType(.password)
                    .focused($focusedField, equals: .password)
                    .submitLabel(.go)
                    .onSubmit { submit() }
                    .modifier(RevioInputStyle(focused: focusedField == .password))
                    .accessibilityLabel("Password")

                Button(action: submit) {
                    Text("Sign in")
                        .opacity(busy ? 0 : 1)
                        .overlay {
                            if busy { ProgressView().controlSize(.small) }
                        }
                        .accessibilityLabel(busy ? "Signing in" : "Sign in")
                }
                .buttonStyle(RevioPrimaryButtonStyle(font: RevioDesign.Typography.authAction))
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

    private var dividerLine: some View {
        Rectangle()
            .fill(RevioDesign.Colors.border)
            .frame(height: RevioDesign.Border.standard)
            .accessibilityHidden(true)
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
        guard !busy, !requestedInitialFocus else { return }
        requestedInitialFocus = true
        focusedField = .email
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
