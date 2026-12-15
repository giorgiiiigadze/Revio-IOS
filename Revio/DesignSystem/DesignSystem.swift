import SwiftUI

/// Shared visual values. Prefer native SwiftUI metrics unless Revio needs a custom treatment.
enum RevioDesign {
    enum Colors {
        static let success = Color.green
        static let warning = Color.orange
        static let error = Color.red
        static let neutral = Color.secondary
        static let background = Color("AuthBackground")
        static let tabPageBackground = Color("TabPageBackground")
        static let lightProgressTrack = Color(white: 0.90)
        static let exerciseSessionBackground = Color(white: 28.0 / 255.0)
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
        static let authTitle = Font.custom("Sansation-Bold", size: 26, relativeTo: .title2)
        static let authAction = Font.custom("Sansation-Bold", size: 17, relativeTo: .body)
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
        static let recallPreviewHeight: CGFloat = 240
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
                    ? (premium ? AnyShapeStyle(RevioPremiumStyle.gradient) : AnyShapeStyle(face))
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
                        .fill(premium ? AnyShapeStyle(RevioPremiumStyle.gradient) : AnyShapeStyle(edge))
                        .brightness(premium ? -0.22 : 0)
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
    case green = "Green"
    case coral = "Coral"
    case lime = "Lime"
    case purple = "Purple"
    case cyan = "Cyan"
    case amber = "Amber"

    static func forBadge(_ title: String) -> Self {
        let normalized = title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let index = normalized.utf8.reduce(0) { ($0 * 31 + Int($1)) % allCases.count }
        return allCases[index]
    }

    var base: Color { Color(rawValue + "Base") }
    var dark: Color { Color(rawValue + "Dark") }
    var ultraLight: Color { Color(rawValue + "UltraLight") }

    var usesDarkTextOnBase: Bool {
        switch self {
        case .green, .lime, .cyan, .amber: true
        case .blue, .coral, .purple: false
        }
    }

    var foreground: Color { usesDarkTextOnBase ? .black : .white }
}


enum RevioPremiumStyle {
    static let gradient = LinearGradient(
        colors: ["Blue", "Purple", "Pink", "Rose", "Gold"].map { Color("Premium" + $0) },
        startPoint: .leading,
        endPoint: .trailing
    )
}


private struct RevioButtonShine: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var progress: CGFloat = -1

    var body: some View {
        GeometryReader { geometry in
            if !reduceMotion && scenePhase == .active {
                HStack(spacing: 8) {
                    ForEach([64.0, 44.0], id: \.self) { width in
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
                    withAnimation(.easeInOut(duration: 0.8)) { progress = 2 }
                    try await Task.sleep(for: .seconds(4))
                }
            } catch {
                // SwiftUI cancels the task when the button leaves the screen.
            }
        }
    }
}
