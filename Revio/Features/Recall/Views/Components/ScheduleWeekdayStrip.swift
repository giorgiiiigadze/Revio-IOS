import SwiftUI

struct ScheduleWeekdayStrip: View {
    struct Day: Identifiable {
        let date: Date
        let completedReviews: Int
        let pendingReviews: Int

        var id: Date { date }
    }

    let days: [Day]
    var referenceDate = Date.now
    var showsSkeleton = false

    @Environment(\.calendar) private var calendar
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var markerSize = 18.0

    private let checkmarkColor = RevioDesign.Colors.brand

    var body: some View {
        if showsSkeleton {
            skeleton
        } else {
            columns { dayColumn($0) }
        }
    }

    private func columns<Column: View>(@ViewBuilder _ column: @escaping (Day) -> Column) -> some View {
        HStack(alignment: .top, spacing: 2) {
            ForEach(days) { day in
                column(day)
                    .frame(maxWidth: .infinity, alignment: columnAlignment(for: day))
            }
        }
    }

    private var skeleton: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
            let phase = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.6) / 1.6
            columns { _ in
                VStack(spacing: 6) {
                    Text("Mon")
                        .font(RevioDesign.Typography.authAction)
                        .hidden()
                        .overlay { Capsule().frame(height: 10) }
                    Text("14")
                        .font(.custom("Sansation-Bold", size: 22, relativeTo: .title3))
                        .hidden()
                        .overlay { Capsule().frame(height: 14) }
                    Circle().frame(width: markerSize, height: markerSize)
                }
            }
            .foregroundStyle(Color(white: colorScheme == .dark ? 0.22 : 0.82))
            .opacity(reduceMotion ? 1 : 0.85 + 0.15 * cos(phase * 2 * .pi))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading schedule")
    }

    private func columnAlignment(for day: Day) -> Alignment {
        if day.id == days.first?.id { return .leading }
        if day.id == days.last?.id { return .trailing }
        return .center
    }

    private func dayColumn(_ day: Day) -> some View {
        let totalReviews = day.completedReviews + day.pendingReviews
        let isOverdue = day.pendingReviews > 0
            && calendar.compare(day.date, to: referenceDate, toGranularity: .day) == .orderedAscending

        return VStack(spacing: 6) {
            Text(day.date, format: .dateTime.weekday(.abbreviated))
                .font(RevioDesign.Typography.authAction)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.65)

            Text(day.date, format: .dateTime.day())
                .font(.custom("Sansation-Bold", size: 22, relativeTo: .title3))

            Group {
                if isOverdue {
                    filledMarker("exclamationmark", color: RevioDesign.Colors.brandEdge)
                } else if day.pendingReviews > 0 {
                    Circle()
                        .strokeBorder(colorScheme == .dark ? Color.white : Color.black, lineWidth: 1.5)
                        .frame(width: markerSize, height: markerSize)
                } else if totalReviews > 0 {
                    filledMarker("checkmark", color: checkmarkColor)
                }
            }
            .frame(height: markerSize)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(day.date.formatted(date: .complete, time: .omitted)))
        .accessibilityValue(reviewStatus(for: day, total: totalReviews, isOverdue: isOverdue))
    }

    private func reviewStatus(for day: Day, total: Int, isOverdue: Bool) -> Text {
        if total == 0 { return Text("No reviews scheduled") }
        if isOverdue { return Text("\(day.pendingReviews) overdue out of \(total) reviews") }
        return Text("\(day.completedReviews) of \(total) reviews complete")
    }

    private func filledMarker(_ symbol: String, color: Color) -> some View {
        Circle()
            .fill(color)
            .frame(width: markerSize, height: markerSize)
            .overlay {
                Image(systemName: symbol)
                    .font(.system(size: markerSize * 0.55, weight: .bold))
                    .foregroundStyle(.black)
            }
    }
}

#Preview("Schedule — Weekdays") {
    scheduleWeekdayPreview(showsSkeleton: false)
}

#Preview("Schedule — Loading Skeleton") {
    scheduleWeekdayPreview(showsSkeleton: true)
}

private func scheduleWeekdayPreview(showsSkeleton: Bool) -> some View {
    let calendar = Calendar(identifier: .gregorian)
    let counts = [(2, 0), (1, 0), (1, 1), (0, 0), (0, 2), (0, 1), (0, 0)]
    let sampleDays = counts.enumerated().compactMap { index, reviews -> ScheduleWeekdayStrip.Day? in
        guard let date = calendar.date(from: DateComponents(year: 2026, month: 9, day: 14 + index)) else {
            return nil
        }
        return .init(date: date, completedReviews: reviews.0, pendingReviews: reviews.1)
    }
    let friday = calendar.date(from: DateComponents(year: 2026, month: 9, day: 18)) ?? .now

    return VStack(alignment: .leading, spacing: 24) {
        Text("September 2026")
            .font(RevioDesign.Typography.authTitle)
        ScheduleWeekdayStrip(days: sampleDays, referenceDate: friday, showsSkeleton: showsSkeleton)
    }
    .padding(20)
    .frame(maxHeight: .infinity, alignment: .top)
    .background(RevioDesign.Colors.background.ignoresSafeArea())
    .preferredColorScheme(.dark)
}
