import SwiftUI

extension View {
    /// Rolls the changed letters of a text into place, one after another, when `value` changes.
    func rollingText<Value: Equatable>(value: Value) -> some View {
        modifier(RollingText(value: value))
    }
}

private struct RollingText<Value: Equatable>: ViewModifier {
    let value: Value

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .contentTransition(reduceMotion ? .identity : .numericText())
            .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: value)
    }
}

#if DEBUG
#Preview("Rolling Text") {
    @Previewable @State var isYearly = false

    VStack(spacing: RevioDesign.Spacing.large) {
        Button { isYearly.toggle() } label: {
            BusyLabel(title: isYearly ? "Try 1 week free" : "Continue", isBusy: false)
        }
        .buttonStyle(RevioPrimaryButtonStyle(font: RevioDesign.Typography.authAction))

        Text(isYearly ? "Billed 39,99 € yearly" : "Billed 1,99 € weekly")
            .font(.subheadline)
            .rollingText(value: isYearly)
    }
    .padding()
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(RevioDesign.Colors.exerciseSessionBackground)
    .preferredColorScheme(.dark)
}
#endif
