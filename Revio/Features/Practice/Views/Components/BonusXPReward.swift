import SwiftUI

/// Pops in beside the praise when the bonus question is answered correctly.
struct BonusXPReward: View {
    /// The normal points and the bonus together.
    let amount: Int
    /// The coin has flown off to the brain. Its place stays empty.
    var coinHasLeft = false
    /// Gets the coin's global frame at the moment it leaves.
    var coinLeft: (CGRect) -> Void = { _ in }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasLanded = false

    var body: some View {
        let settled = hasLanded || reduceMotion

        HStack(spacing: RevioDesign.Spacing.small) {
            Image("XPCoin")
                .resizable()
                .scaledToFit()
                .frame(height: 32)
                .background {
                    // Read only now, when the panel and the coin have stopped moving.
                    GeometryReader { geometry in
                        Color.clear.onChange(of: coinHasLeft) { _, hasLeft in
                            if hasLeft { coinLeft(geometry.frame(in: .global)) }
                        }
                    }
                }
                .opacity(coinHasLeft ? 0 : 1)
                .rotationEffect(.degrees(settled ? 0 : -25))

            Text("+\(amount) XP")
                .font(.custom("Sansation-Bold", size: 20, relativeTo: .title3))
                .foregroundStyle(RevioDesign.Colors.xpText)
                .fixedSize()
        }
        .scaleEffect(settled ? 1 : 0.4)
        .opacity(settled ? 1 : 0)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(amount) XP earned with the bonus")
        .onAppear {
            guard !reduceMotion else { return }
            // Waits for the panel to arrive, so the pop is noticed.
            withAnimation(.spring(duration: 0.5, bounce: 0.5).delay(0.25)) { hasLanded = true }
        }
    }
}
