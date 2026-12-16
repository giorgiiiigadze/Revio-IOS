import SwiftUI

struct HomeSectionContainer: View {
    let title: String
    let subtitle: String

    var palette: RevioBadgePalette = .blue
    private let cornerRadius: CGFloat = 16
    private let edgeHeight: CGFloat = 3

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .foregroundStyle(.white.opacity(0.7))
                .font(.custom("Sansation-Bold", size: 17, relativeTo: .subheadline))

            Text(subtitle)
                .font(.custom("Sansation-Bold", size: 18, relativeTo: .subheadline))
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(palette.base, in: shape)
        .background { shape.fill(palette.dark).offset(y: edgeHeight) }
        .padding(.bottom, edgeHeight)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

#Preview("Section Container", traits: .sizeThatFitsLayout) {
    HomeSectionContainer(
        title: "Section 1, Machine Learning",
        subtitle: "Refresh your knowledge"
    )
    .padding(20)
    .background(RevioDesign.Colors.tabPageBackground)
    .preferredColorScheme(.dark)
}
