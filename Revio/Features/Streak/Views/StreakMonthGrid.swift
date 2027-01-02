import SwiftUI

/// One month of the streak. Studied days are filled and frozen days are iced over.
struct StreakMonthGrid: View {
    let month: Date
    let kinds: [String: StreakDay.Kind]

    private let calendar = Calendar.streak

    var body: some View {
        let blanks = StreakModel.leadingBlanks(in: month)
        let cells: [Date?] = Array(repeating: nil, count: blanks) + StreakModel.dates(in: month)

        VStack(spacing: RevioDesign.Spacing.xSmall) {
            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { column in
                    Text(calendar.veryShortStandaloneWeekdaySymbols[(calendar.firstWeekday - 1 + column) % 7])
                        .font(.custom("Sansation-Bold", size: 13, relativeTo: .caption))
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)

            // Always six rows, so the days keep their size from month to month.
            ForEach(0..<6, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { column in
                        let index = row * 7 + column
                        Group {
                            if cells.indices.contains(index), let date = cells[index] {
                                dayCell(date)
                            } else {
                                Color.clear
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
        }
    }

    private func dayCell(_ date: Date) -> some View {
        let kind = kinds[RecallService.day(date)]
        let isToday = calendar.isDateInToday(date)

        return ZStack {
            switch kind {
            case .studied: Circle().fill(.white)
            case .frozen:
                // Its circle fills 100 of the artwork's 160 points. A little smaller than
                // the other days, so the icicles stay clear of the day below.
                Image("FrozenDay")
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(1.4)
            case nil: Color.clear
            }

            if isToday, kind != .studied {
                Circle().strokeBorder(.white, lineWidth: 2)
            }

            if kind != .frozen {
                Text(calendar.component(.day, from: date), format: .number)
                    .font(.custom("Sansation-Bold", size: 15, relativeTo: .subheadline))
                    .foregroundStyle(kind == .studied ? Color.black : .white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
        }
        .frame(maxWidth: 34, maxHeight: 34)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(date, format: .dateTime.month(.wide).day()))
        .accessibilityValue(kind == .studied ? "Studied" : kind == .frozen ? "Streak freeze used" : "Not studied")
    }
}
