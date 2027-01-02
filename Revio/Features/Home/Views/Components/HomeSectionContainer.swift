import SwiftUI

struct HomeSectionContainer: View {
    let title: String
    let subtitle: String

    var palette: RevioBadgePalette = .blue
    let action: () -> Void
    private let cornerRadius = RevioDesign.Radius.large
    private let edgeHeight: CGFloat = 3

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        Button(action: action) {
            VStack(alignment: .leading, spacing: RevioDesign.Spacing.xSmall) {
                Text(title)
                    .foregroundStyle(.white.opacity(0.7))
                    .font(.custom("Sansation-Bold", size: 17, relativeTo: .subheadline))

                Text(subtitle)
                    .font(.custom("Sansation-Bold", size: 18, relativeTo: .subheadline))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(RevioDesign.Spacing.large)
            .background(palette.base, in: shape)
            .transaction {
                $0.animation = nil
                $0.disablesAnimations = true
            }
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(RevioRaisedContainerButtonStyle(
            cornerRadius: cornerRadius,
            depth: edgeHeight,
            edge: palette.dark
        ))
    }
}

#Preview("Section Container", traits: .sizeThatFitsLayout) {
    HomeSectionContainer(
        title: "Section 1, Machine Learning",
        subtitle: "Refresh your knowledge"
    ) {}
    .padding(RevioDesign.Spacing.xLarge)
    .background(RevioDesign.Colors.tabPageBackground)
    .preferredColorScheme(.dark)
}
