import SwiftUI

struct ScheduleFirstRecallCard: View {
    // TodaySummaryCard takes this card's place on Home, so it shares these.
    static let cornerRadius: CGFloat = 16
    static let contentPadding: CGFloat = 16
    static let textSpacing: CGFloat = 6
    static let minHeight = illustrationHeight - illustrationOverhang + 8

    private static let illustrationWidth: CGFloat = 96
    private static let illustrationHeight = illustrationWidth * 428 / 304
    private static let illustrationOverhang: CGFloat = 20
    private let illustrationTrailing: CGFloat = 12
    private let illustrationSpacing: CGFloat = 8

    private let backgroundColor = Color("BlueDark")
    private let subtitleColor = Color(red: 197.0 / 255, green: 203.0 / 255, blue: 222.0 / 255)

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
        let stacksIllustration = dynamicTypeSize.isAccessibilitySize

        VStack(alignment: .leading, spacing: Self.textSpacing) {
            if stacksIllustration {
                clockIllustration
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.top, -Self.illustrationOverhang)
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
        .padding(.leading, Self.contentPadding)
        .padding(.trailing, stacksIllustration ? Self.contentPadding : Self.illustrationWidth + illustrationTrailing + illustrationSpacing)
        .padding(.vertical, Self.contentPadding)
        .frame(maxWidth: .infinity, minHeight: Self.minHeight, alignment: .topLeading)
        .background(backgroundColor, in: shape)
        .overlay(alignment: .topTrailing) {
            if !stacksIllustration {
                clockIllustration
                    .padding(.trailing, illustrationTrailing)
                    .offset(y: -Self.illustrationOverhang)
            }
        }
        .padding(.top, Self.illustrationOverhang)
    }

    private var clockIllustration: some View {
        Image("FirstRecallClock")
            .resizable()
            .scaledToFit()
            .frame(width: Self.illustrationWidth)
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
