import SwiftUI

struct FilterContainer<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let title: (Option) -> LocalizedStringKey

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.self) { option in
                Button {
                    selection = option
                } label: {
                    Text(title(option))
                        .font(.custom("Sansation-Bold", size: 16, relativeTo: .subheadline))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background {
                            if selection == option {
                                Capsule().fill(RevioDesign.Colors.tabPageBackground)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == option ? .isSelected : [])
            }
        }
        .padding(RevioDesign.Spacing.xSmall)
        .background(Color("HomeStepSurface"), in: Capsule())
    }
}

enum FilterPeriod: CaseIterable {
    case day, week, month, year

    var title: LocalizedStringKey {
        switch self {
        case .day: "Day"
        case .week: "Week"
        case .month: "Month"
        case .year: "Year"
        }
    }

    var calendarComponent: Calendar.Component {
        switch self {
        case .day: .day
        case .week: .weekOfYear
        case .month: .month
        case .year: .year
        }
    }
}

#Preview("FilterContainer — Dark") {
    @Previewable @State var selection: FilterPeriod = .week

    FilterContainer(options: FilterPeriod.allCases, selection: $selection) { $0.title }
        .padding(RevioDesign.Spacing.page)
        .frame(width: 390)
        .background(RevioDesign.Colors.tabPageBackground)
        .preferredColorScheme(.dark)
}
