import SwiftUI

/// Shared visual values. Prefer native SwiftUI metrics unless Revio needs a custom treatment.
enum RevioDesign {
    enum Colors {
        static let brand = Color("BlueBase")
        static let brandEdge = Color("BlueDark")
        static let green = Color(red: 0, green: 208.0 / 255, blue: 67.0 / 255)
        static let incorrectAnswerFill = Color(red: 191.0 / 255, green: 36.0 / 255, blue: 29.0 / 255)
        static let incorrectAnswerBorder = Color(red: 1, green: 98.0 / 255, blue: 89.0 / 255)
        static let success = Color(red: 40.0 / 255, green: 204.0 / 255, blue: 87.0 / 255)
        static let successEdge = Color(red: 20.0 / 255, green: 180.0 / 255, blue: 64.0 / 255)
        static let successBackground = Color(red: 1.0 / 255, green: 55.0 / 255, blue: 15.0 / 255)
        static let warning = brand
        static let error = brand
        static let background = Color("AuthBackground")
        static let tabPageBackground = Color("TabPageBackground")
        static let lightProgressTrack = Color(white: 0.90)
        static let exerciseProgressFill = Color(red: 42.0 / 255, green: 230.0 / 255, blue: 107.0 / 255)
        static let exerciseProgressEdge = Color(red: 8.0 / 255, green: 127.0 / 255, blue: 109.0 / 255)
        static let exerciseSessionBackground = tabPageBackground
        static let surface = Color("AuthSurface")
        static let textPrimary = Color.primary
        static let textSecondary = Color.secondary
        static let border = Color("ControlBorder")
        static let focus = Color.primary
        static let action = Color.white
        static let actionEdge = Color(white: 179.0 / 255.0)
        static let onAction = Color.black
    }

    enum Typography {
        static let sectionTitle: Font = Bundle.main.url(forResource: "GeneralSans-Bold", withExtension: "otf") != nil
            ? .custom("GeneralSans-Bold", size: 20, relativeTo: .title3)
            : .title3.bold()
        static let sectionDescription: Font = Bundle.main.url(forResource: "GeneralSans-Medium", withExtension: "otf") != nil
            ? .custom("GeneralSans-Medium", size: 16, relativeTo: .subheadline)
            : .subheadline.weight(.medium)
        static let pageTitle = Font.custom("Sansation-Bold", size: 17, relativeTo: .headline)
        static let authTitle = Font.custom("Sansation-Bold", size: 26, relativeTo: .title2)
        static let authAction = Font.custom("Sansation-Bold", size: 17, relativeTo: .body)
        static let conceptCardAction = Font.custom("Sansation-Bold", size: 16, relativeTo: .subheadline)
        static let authLink = Font.custom("Sansation-Bold", size: 17, relativeTo: .body)
        static let authPrompt = Font.custom("Sansation-Regular", size: 17, relativeTo: .body)
    }

    enum Spacing {
        static let small: CGFloat = 8
        static let medium: CGFloat = 12
        static let large: CGFloat = 24
        static let section: CGFloat = 32
        static let authTitleBottom: CGFloat = 4
        static let authFooter: CGFloat = 20
    }

    enum Size {
        static let controlMinHeight: CGFloat = 44
        static let buttonMinHeight: CGFloat = 48
        static let buttonDepth: CGFloat = 4
        static let contentMaxWidth: CGFloat = 420
        static let providerIcon: CGFloat = 22
    }

    enum Radius {
        static let input: CGFloat = 8
    }

    enum Border {
        static let standard: CGFloat = 1
        static let focused: CGFloat = 2
    }
}

struct RevioPlainButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.primary)
            .frame(minWidth: RevioDesign.Size.controlMinHeight, minHeight: RevioDesign.Size.controlMinHeight)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.65 : 1)
    }
}

struct RevioRaisedContainerButtonStyle<Edge: ShapeStyle>: ButtonStyle {
    let cornerRadius: CGFloat
    let depth: CGFloat
    let edge: Edge
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(y: isEnabled && configuration.isPressed ? depth : 0)
            .background {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(edge)
                    .offset(y: depth)
            }
            .padding(.bottom, depth)
            .contentShape(RoundedRectangle(cornerRadius: cornerRadius))
    }
}

struct RevioInputStyle: ViewModifier {
    let focused: Bool

    func body(content: Content) -> some View {
        content
            .font(.body)
            .padding(.horizontal, RevioDesign.Spacing.medium)
            .padding(.vertical, RevioDesign.Spacing.small)
            .frame(minHeight: RevioDesign.Size.controlMinHeight)
            .background(RevioDesign.Colors.background)
            .clipShape(.rect(cornerRadius: RevioDesign.Radius.input))
            .overlay {
                RoundedRectangle(cornerRadius: RevioDesign.Radius.input)
                    .strokeBorder(focused ? RevioDesign.Colors.focus : RevioDesign.Colors.border,
                                  lineWidth: focused ? RevioDesign.Border.focused : RevioDesign.Border.standard)
            }
    }
}

struct RevioPrimaryButtonStyle: ButtonStyle {
    var font: Font = .body.weight(.semibold)
    var face = RevioDesign.Colors.action
    var edge = RevioDesign.Colors.actionEdge
    var foreground = RevioDesign.Colors.onAction
    var premium = false
    var disabledFace = RevioDesign.Colors.surface
    var disabledForeground = RevioDesign.Colors.textSecondary

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let depth = RevioDesign.Size.buttonDepth
        let isPressed = isEnabled && configuration.isPressed

        return configuration.label
            .font(font)
            .foregroundStyle(isEnabled ? foreground : disabledForeground)
            .padding(.horizontal, RevioDesign.Spacing.large)
            .padding(.vertical, RevioDesign.Spacing.small)
            .frame(maxWidth: .infinity, minHeight: RevioDesign.Size.buttonMinHeight)
            .background(
                isEnabled
                    ? AnyShapeStyle(face)
                    : AnyShapeStyle(disabledFace),
                in: Capsule()
            )
            .overlay {
                if premium && isEnabled {
                    RevioButtonShine()
                        .clipShape(Capsule())
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .offset(y: isPressed ? depth : 0)
            .background {
                if isEnabled {
                    Capsule()
                        .fill(edge)
                        .offset(y: depth)
                }
            }
            .padding(.bottom, depth)
            .contentShape(Rectangle())
    }
}

/// Visual placeholders only; provider authentication will be connected separately.
struct AuthProviderPlaceholder: View {
    enum Provider { case google, apple }
    let provider: Provider

    var body: some View {
        Button {} label: {
            Group {
                if provider == .apple {
                    Image(systemName: "apple.logo")
                        .font(.title2)
                } else {
                    Image("GoogleMark")
                        .renderingMode(.original)
                        .resizable()
                        .scaledToFit()
                        .frame(width: RevioDesign.Size.providerIcon, height: RevioDesign.Size.providerIcon)
                }
            }
            .foregroundStyle(RevioDesign.Colors.textPrimary)
            .frame(maxWidth: .infinity, minHeight: RevioDesign.Size.buttonMinHeight)
            .overlay(Capsule().strokeBorder(RevioDesign.Colors.border, lineWidth: RevioDesign.Border.standard))
            .contentShape(Capsule())
        }
        .buttonStyle(AuthProviderPlaceholderStyle())
        .disabled(true)
        .accessibilityLabel(provider == .apple ? "Sign in with Apple" : "Sign in with Google")
        .accessibilityHint("Coming soon")
    }
}

/// Preserve provider artwork colors while the placeholder remains disabled to interaction.
private struct AuthProviderPlaceholderStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
    }
}

struct AuthProviderOptions: View {
    var body: some View {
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
    }

    private var dividerLine: some View {
        Rectangle()
            .fill(RevioDesign.Colors.border)
            .frame(height: RevioDesign.Border.standard)
            .accessibilityHidden(true)
    }
}


// Stable badge colors shared by covers, badges, and exercise actions.
enum RevioBadgePalette: String, CaseIterable {
    case blue = "Blue"

    case coral = "Coral"
    case purple = "Purple"
    case cyan = "Cyan"

    static func forConcept(at index: Int) -> Self {
        allCases[index % allCases.count]
    }

    var base: Color { Color(rawValue + "Soft") }
    var dark: Color { Color(rawValue + "Strong") }
    var foreground: Color { .black }
}

private struct RevioButtonShine: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var progress: CGFloat = -1

    var body: some View {
        GeometryReader { geometry in
            if !reduceMotion && scenePhase == .active {
                HStack(spacing: 8) {
                    ForEach([74.0, 54.0], id: \.self) { width in
                        Rectangle()
                            .fill(LinearGradient(
                                colors: [.clear, .white.opacity(0.4), .clear],
                                startPoint: .leading,
                                endPoint: .trailing
                            ))
                            .frame(width: width)
                    }
                }
                .frame(height: geometry.size.height * 3)
                .rotationEffect(.degrees(20))
                .position(
                    x: geometry.size.width * progress,
                    y: geometry.size.height / 2
                )
            }
        }
        .task(id: reduceMotion || scenePhase != .active) {
            guard !reduceMotion, scenePhase == .active else { return }
            do {
                try await Task.sleep(for: .seconds(1.5))
                while !Task.isCancelled {
                    var reset = Transaction()
                    reset.disablesAnimations = true
                    withTransaction(reset) { progress = -1 }
                    try await Task.sleep(for: .milliseconds(40))
                    withAnimation(.easeInOut(duration: 1.4)) { progress = 2 }
                    try await Task.sleep(for: .seconds(4))
                }
            } catch {
                // SwiftUI cancels the task when the button leaves the screen.
            }
        }
    }
}
