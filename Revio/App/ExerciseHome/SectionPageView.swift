import SwiftUI

struct SectionPageView: View {
    let title: String
    let palette: RevioBadgePalette

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        header
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(palette.base.ignoresSafeArea())
    }

    private var header: some View {
        HStack(spacing: RevioDesign.Spacing.medium) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(.white)
            }
            .buttonStyle(RevioPlainButtonStyle())
            .accessibilityLabel("Close section")

            Text(title)
                .font(RevioDesign.Typography.pageTitle)
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)

            Color.clear
                .frame(width: RevioDesign.Size.controlMinHeight, height: RevioDesign.Size.controlMinHeight)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
    }
}

#Preview("Section Page") {
    SectionPageView(title: "Machine Learning", palette: .blue)
}
