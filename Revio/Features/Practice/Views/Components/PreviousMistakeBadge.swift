import SwiftUI

/// Marks a question that was answered wrong before. Sits above the question text, like the bonus badge.
struct PreviousMistakeBadge: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasLanded = false

    var body: some View {
        let settled = hasLanded || reduceMotion

        HStack(spacing: RevioDesign.Spacing.small) {
            Image(systemName: "repeat")
                .font(.system(size: 14, weight: .heavy))
                .foregroundStyle(.white)
                // Turns with the repeat arrows, as if the question comes around again.
                .rotationEffect(.degrees(settled ? 0 : -180))
                .frame(width: 30, height: 30)
                .background(RevioDesign.Colors.mistake, in: Circle())
                .scaleEffect(settled ? 1 : 0.4)

            Text("Previous Mistake")
                .font(.custom("Sansation-Bold", size: 15, relativeTo: .subheadline))
                .foregroundStyle(colorScheme == .dark ? RevioDesign.Colors.mistake : RevioDesign.Colors.mistakeEdge)
        }
        .accessibilityElement(children: .combine)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.spring(duration: 0.6, bounce: 0.4).delay(0.15)) { hasLanded = true }
        }
    }
}
