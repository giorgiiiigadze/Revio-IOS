import SwiftUI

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

struct RevioPrimaryButtonStyle: ButtonStyle {
    var font: Font = .body.weight(.semibold)
    var face = RevioDesign.Colors.action
    var edge = RevioDesign.Colors.actionEdge
    var foreground = RevioDesign.Colors.onAction
    var premium = false
    /// Replaces the face with these colors, and the edge with darker versions of them.
    var gradient: [Color]?
    var disabledFace = RevioDesign.Colors.surface
    var disabledForeground = RevioDesign.Colors.textSecondary

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let depth = RevioDesign.Size.buttonDepth
        let isPressed = isEnabled && configuration.isPressed

        return configuration.label
            .font(font)
            .foregroundStyle(isEnabled ? foreground : disabledForeground)
            .padding(.horizontal, RevioDesign.Spacing.xxLarge)
            .padding(.vertical, RevioDesign.Spacing.small)
            .frame(maxWidth: .infinity, minHeight: RevioDesign.Size.buttonMinHeight)
            .background(
                isEnabled
                    ? fill(face)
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
                        .fill(fill(edge, darkenedBy: 0.35))
                        .offset(y: depth)
                }
            }
            .padding(.bottom, depth)
            .contentShape(Rectangle())
    }

    private func fill(_ color: Color, darkenedBy amount: Double = 0) -> AnyShapeStyle {
        guard let gradient else { return AnyShapeStyle(color) }
        return AnyShapeStyle(LinearGradient(
            colors: gradient.map { $0.mix(with: .black, by: amount) },
            startPoint: .leading,
            endPoint: .trailing
        ))
    }
}

/// Slanted bands of light that cross a surface.
struct ShineBands: View {
    let color: Color
    let height: CGFloat
    var widths: [CGFloat] = [74, 54]

    var body: some View {
        HStack(spacing: 8) {
            ForEach(widths, id: \.self) { width in
                Rectangle()
                    .fill(LinearGradient(colors: [.clear, color, .clear], startPoint: .leading, endPoint: .trailing))
                    .frame(width: width)
            }
        }
        .frame(height: height)
        .rotationEffect(.degrees(20))
    }
}

private struct RevioButtonShine: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var progress: CGFloat = -1

    var body: some View {
        GeometryReader { geometry in
            if !reduceMotion && scenePhase == .active {
                ShineBands(color: .white.opacity(0.4), height: geometry.size.height * 3)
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
