import SwiftUI

/// Rev peeking out of the corner of an empty card. Its content is still to come.
/// Same size and shape as ScheduleFirstRecallCard, which Home shows before the first review.
struct TodaySummaryCard: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: ScheduleFirstRecallCard.cornerRadius, style: .continuous)

        Color("SummaryBackground")
            .frame(maxWidth: .infinity)
            .frame(height: ScheduleFirstRecallCard.minHeight)
            .overlay(alignment: .bottomTrailing) {
                RevLookingUp(size: 128)
                    .rotationEffect(.degrees(-12))
                    .offset(x: 18, y: 32)
            }
            .clipShape(shape)
            .overlay { shape.strokeBorder(RevioDesign.Colors.brand.opacity(0.45), lineWidth: 1) }
            .accessibilityHidden(true)
    }
}

#if DEBUG
#Preview("Today Summary") {
    TodaySummaryCard()
        .padding(21)
        .frame(maxHeight: .infinity)
        .background(RevioDesign.Colors.tabPageBackground)
        .preferredColorScheme(.dark)
}
#endif
