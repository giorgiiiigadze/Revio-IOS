import SwiftUI

struct ScheduleTimeline: View {
    let date: Date

    @Environment(\.calendar) private var calendar
    @ScaledMetric(relativeTo: .body) private var slotHeight: CGFloat = 48

    private let slotDuration: TimeInterval = 15 * 60

    var body: some View {
        if let day = calendar.dateInterval(of: .day, for: date) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(slots(in: day), id: \.self) { time in
                            Text(time, format: .dateTime.hour().minute())
                                .font(RevioDesign.Typography.authPrompt)
                                .monospacedDigit()
                                .foregroundStyle(Color(white: 0.68))
                                .frame(maxWidth: .infinity, minHeight: slotHeight, alignment: .topLeading)
                                .id(time)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                }
                .task(id: day.start) {
                    proxy.scrollTo(initialSlot(in: day, now: .now), anchor: .top)
                }
            }
        }
    }

    private func slots(in day: DateInterval) -> [Date] {
        stride(
            from: day.start.timeIntervalSinceReferenceDate,
            to: day.end.timeIntervalSinceReferenceDate,
            by: slotDuration
        ).map(Date.init(timeIntervalSinceReferenceDate:))
    }

    private func initialSlot(in day: DateInterval, now: Date) -> Date {
        let startingTime = calendar.isDate(now, inSameDayAs: day.start)
            ? now
            : calendar.date(bySettingHour: 8, minute: 0, second: 0, of: day.start) ?? day.start
        let elapsed = startingTime.timeIntervalSince(day.start)
        let slotIndex = floor(elapsed / slotDuration)
        return day.start.addingTimeInterval(slotIndex * slotDuration)
    }
}
