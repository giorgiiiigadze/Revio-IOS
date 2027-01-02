import SwiftUI

struct ScheduleFirstRecallCard: View {
    private let cornerRadius = RevioDesign.Radius.large
    private let contentPadding = RevioDesign.Spacing.large
    private let textSpacing = RevioDesign.Spacing.xSmall
    private let illustrationWidth: CGFloat = 96
    private let illustrationTrailing = RevioDesign.Spacing.medium
    private let illustrationOverhang: CGFloat = 20
    private let illustrationSpacing = RevioDesign.Spacing.small

    private let backgroundColor = RevioDesign.Colors.brand
    private let subtitleColor = Color(red: 197.0 / 255, green: 203.0 / 255, blue: 222.0 / 255)

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let illustrationHeight = illustrationWidth * 428 / 304
        let stacksIllustration = dynamicTypeSize.isAccessibilitySize

        VStack(alignment: .leading, spacing: textSpacing) {
            if stacksIllustration {
                clockIllustration
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.top, -illustrationOverhang)
            }

            Text("Schedule your first recall")
                .font(.custom("Sansation-Bold", size: 18, relativeTo: .headline))
                .foregroundStyle(.white)
                .accessibilityAddTraits(.isHeader)

            Text("Recall your knowledge.")
                .font(.custom("Sansation-Regular", size: 18, relativeTo: .subheadline))
                .foregroundStyle(subtitleColor)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.leading, contentPadding)
        .padding(.trailing, stacksIllustration ? contentPadding : illustrationWidth + illustrationTrailing + illustrationSpacing)
        .padding(.vertical, contentPadding)
        .frame(maxWidth: .infinity, minHeight: illustrationHeight - illustrationOverhang + 8, alignment: .topLeading)
        .background(backgroundColor, in: shape)
        .overlay(alignment: .topTrailing) {
            if !stacksIllustration {
                clockIllustration
                    .padding(.trailing, illustrationTrailing)
                    .offset(y: -illustrationOverhang)
            }
        }
        .padding(.top, illustrationOverhang)
    }

    private var clockIllustration: some View {
        Image("FirstRecallClock")
            .resizable()
            .scaledToFit()
            .frame(width: illustrationWidth)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }
}

#Preview("Schedule Your First Recall", traits: .sizeThatFitsLayout) {
    ScheduleFirstRecallCard()
        .padding(RevioDesign.Spacing.xLarge)
        .frame(width: 390)
        .background(RevioDesign.Colors.background)
        .preferredColorScheme(.dark)
}
