import SwiftUI

/// Marks the question that is worth extra XP. Sits above the question text.
struct BonusXPBadge: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasLanded = false

    var body: some View {
        let settled = hasLanded || reduceMotion

        HStack(spacing: 8) {
            Image("BonusBrain")
                .resizable()
                .scaledToFit()
                .frame(height: 30)
                .scaleEffect(settled ? 1 : 0.4)
                .rotationEffect(.degrees(settled ? 0 : -25))

            Text("Bonus")
                .font(.custom("Sansation-Bold", size: 15, relativeTo: .subheadline))
                .tracking(0.8)
                .textCase(.uppercase)
                .foregroundStyle(RevioDesign.Colors.xpText)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bonus question, \(BonusXP.amount) extra XP")
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.spring(duration: 0.5, bounce: 0.5).delay(0.15)) { hasLanded = true }
        }
    }
}

#if DEBUG
#Preview("Bonus Badge — Dark") {
    BonusBadgePreview().preferredColorScheme(.dark)
}

#Preview("Bonus Badge — Light") {
    BonusBadgePreview().preferredColorScheme(.light)
}

private struct BonusBadgePreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: RevioDesign.Spacing.medium) {
            BonusXPBadge()
            Text("Which gas do plants take in for photosynthesis?")
                .font(RevioDesign.Typography.authTitle)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RevioDesign.Colors.exerciseSessionBackground)
    }
}
#endif
