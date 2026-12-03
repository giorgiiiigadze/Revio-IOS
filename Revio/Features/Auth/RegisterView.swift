import SwiftUI

struct RegisterView: View {
    @Binding var email: String
    @Binding var password: String
    @Binding var firstName: String
    @Binding var lastName: String
    let busy: Bool
    let message: String?
    let register: () -> Void
    let signIn: () -> Void

    private enum Field { case email, password, firstName, lastName }
    @FocusState private var focus: Field?

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: RevioDesign.Spacing.medium) {
                    Text("Create account")
                        .font(RevioDesign.Typography.authTitle)
                        .padding(.bottom, RevioDesign.Spacing.authTitleBottom)
                        .accessibilityAddTraits(.isHeader)
                    AuthProviderOptions()
                    VStack(spacing: RevioDesign.Spacing.small) {
                        TextField("Email", text: $email)
                            .keyboardType(.emailAddress)
                            .textContentType(.username)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .focused($focus, equals: .email)
                            .modifier(RevioInputStyle(focused: focus == .email || focus == nil))
                        SecureField("Password", text: $password)
                            .textContentType(.newPassword)
                            .focused($focus, equals: .password)
                            .modifier(RevioInputStyle(focused: focus == .password))
                        TextField("First name (optional)", text: $firstName)
                            .textContentType(.givenName)
                            .focused($focus, equals: .firstName)
                            .modifier(RevioInputStyle(focused: focus == .firstName))
                        TextField("Last name (optional)", text: $lastName)
                            .textContentType(.familyName)
                            .focused($focus, equals: .lastName)
                            .modifier(RevioInputStyle(focused: focus == .lastName))
                    }
                    Button(action: register) {
                        Text("Create account")
                            .opacity(busy ? 0 : 1)
                            .overlay { if busy { ProgressView().controlSize(.small) } }
                            .accessibilityLabel(busy ? "Creating account" : "Create account")
                    }
                    .buttonStyle(RevioPrimaryButtonStyle(font: RevioDesign.Typography.authAction))
                    .disabled(busy || email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || password.isEmpty)

                    if let message {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(RevioDesign.Colors.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .frame(maxWidth: RevioDesign.Size.contentMaxWidth)
                .padding(.horizontal)
                .padding(.vertical, RevioDesign.Spacing.small)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
        }
        .safeAreaInset(edge: .bottom, spacing: RevioDesign.Spacing.authFooter) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: RevioDesign.Spacing.small) { footer }
                VStack(spacing: RevioDesign.Spacing.small) { footer }
            }
            .padding(.horizontal)
            .padding(.bottom, RevioDesign.Spacing.small)
            .frame(maxWidth: .infinity)
            .background(RevioDesign.Colors.background)
        }
        .background(RevioDesign.Colors.background.ignoresSafeArea())
        .foregroundStyle(RevioDesign.Colors.textPrimary)
    }

    @ViewBuilder private var footer: some View {
        Text("Already have an account?")
            .font(RevioDesign.Typography.authPrompt)
            .foregroundStyle(RevioDesign.Colors.textSecondary)
        Button(action: signIn) {
            Text("Sign In")
                .underline()
                .font(RevioDesign.Typography.authAction)
                .foregroundStyle(RevioDesign.Colors.textPrimary)
                .frame(minHeight: RevioDesign.Size.controlMinHeight)
        }
    }
}
