import SwiftUI

struct ScheduleCalendarCanvas: View {
    var date = Date.now
    var headerText: Text?
    var showsFirstRecallCard = false

    private let headerHeight: CGFloat = 92
    private let topCornerRadius: CGFloat = 30

    var body: some View {
        VStack(spacing: 0) {
            if showsFirstRecallCard {
                ScheduleFirstRecallCard()
                    .padding(.horizontal, 20)
                    .padding(.bottom, 16)
            } else {
                VStack(alignment: .leading) {
                    if let headerText {
                        headerText
                            .font(RevioDesign.Typography.authAction)
                            .foregroundStyle(.black)
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, minHeight: headerHeight, alignment: .leading)
                .background {
                    UnevenRoundedRectangle(
                        topLeadingRadius: topCornerRadius,
                        topTrailingRadius: topCornerRadius
                    )
                    .fill(.white)
                }
            }

            ScheduleTimeline(date: date)
                .frame(maxHeight: .infinity)
                .background {
                    RevioDesign.Colors.exerciseSessionBackground.ignoresSafeArea(edges: .bottom)
                }
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview("Schedule — Calendar Canvas") {
    let sampleDate = Calendar.current.date(from: DateComponents(year: 2026, month: 9, day: 18)) ?? .now
    ScheduleCalendarCanvas(date: sampleDate, headerText: Text("Next review: Photosynthesis\nSeptember 18 at 9:30 AM"))
        .padding(.top, 24)
        .background(RevioDesign.Colors.background.ignoresSafeArea())
        .preferredColorScheme(.dark)
}
