import SwiftUI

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
