import SwiftUI

struct ScheduleFirstRecallCard: View {
    private let cornerRadius: CGFloat = 16
    private let contentPadding: CGFloat = 16
    private let textSpacing: CGFloat = 6
    private let illustrationWidth: CGFloat = 96
    private let illustrationTrailing: CGFloat = 12
    private let illustrationOverhang: CGFloat = 20
    private let illustrationSpacing: CGFloat = 8

    private let backgroundColor = Color(red: 18.0 / 255, green: 31.0 / 255, blue: 87.0 / 255)
    private let borderColor = Color(red: 0, green: 57.0 / 255, blue: 1)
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
                .font(.custom("Sansation-Bold", size: 17, relativeTo: .headline))
                .foregroundStyle(.white)
                .accessibilityAddTraits(.isHeader)

            Text("Time flies. Knowledge doesn't have to.")
                .font(.custom("Sansation-Regular", size: 14, relativeTo: .subheadline))
                .foregroundStyle(subtitleColor)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.leading, contentPadding)
        .padding(.trailing, stacksIllustration ? contentPadding : illustrationWidth + illustrationTrailing + illustrationSpacing)
        .padding(.vertical, contentPadding)
        .frame(maxWidth: .infinity, minHeight: illustrationHeight - illustrationOverhang + 8, alignment: .topLeading)
        .background(backgroundColor, in: shape)
        .overlay { shape.strokeBorder(borderColor, lineWidth: 1.5) }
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
        .padding(20)
        .frame(width: 390)
        .background(RevioDesign.Colors.background)
        .preferredColorScheme(.dark)
}
