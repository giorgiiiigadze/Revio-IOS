import SwiftUI

struct ReviewExerciseContainer: View {
    let title: String
    let subtitle: String
    var subtitleAboveTitle = false
    var highlighted = false
    var cornerRadius: CGFloat = 20
    var depth: CGFloat = 8
    var isClickable = true
    var reviewDate: Date? = nil
    var action: () -> Void = {}

    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 46

    private let border = Color("ExerciseContainerBorder")
    private let overdueRed = RevioDesign.Colors.incorrectAnswerBorder

    private var isOverdue: Bool {
        guard let reviewDate else { return false }
        return reviewDate < Calendar.current.startOfDay(for: .now)
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        let outline = isOverdue ? overdueRed.opacity(0.2) : (highlighted ? RevioDesign.Colors.brand : border)
        let edge = isOverdue ? overdueRed.opacity(0.36) : outline

        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                RoundedRectangle(cornerRadius: 12)
                    .fill(isOverdue ? Color.primary.opacity(0.08) : Color("HomeStepSurface"))
                    .frame(width: iconSize, height: iconSize)
                    .accessibilityHidden(true)
    
                VStack(alignment: .leading, spacing: 6) {
                    if subtitleAboveTitle { subtitleLabel }
                    Text(title)
                        .font(.custom("Sansation-Bold", size: 17, relativeTo: .headline))
                    if !subtitleAboveTitle { subtitleLabel }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(16)
            .foregroundStyle(.primary)
            .background {
                shape.fill(RevioDesign.Colors.tabPageBackground)
                    .overlay {
                        if isOverdue {
                            shape.fill(overdueRed.opacity(0.2))
                        }
                    }
            }
            .overlay {
                shape.strokeBorder(
                    outline,
                    lineWidth: 2
                )
            }
        }
        .buttonStyle(RevioRaisedContainerButtonStyle(
            cornerRadius: cornerRadius,
            depth: depth,
            edge: edge
        ))
        .disabled(!isClickable)
        .accessibilityRemoveTraits(isClickable ? [] : .isButton)
        .accessibilityElement(children: .combine)

    }

    private var subtitleLabel: some View {
        Group {
            if let reviewDate {
                if isOverdue {
                    Text(Calendar.current.isDateInYesterday(reviewDate) ? "Due yesterday" : "Due \(reviewDay(for: reviewDate))")
                } else {
                    HStack(spacing: 10) {
                        Label(reviewDay(for: reviewDate), systemImage: "calendar")
                        Label(reviewDate.formatted(date: .omitted, time: .shortened), systemImage: "clock")
                    }
                }
            } else {
                Text(subtitle)
            }
        }
            .font(.custom("Sansation-Regular", size: 15, relativeTo: .subheadline))
            .foregroundStyle(.secondary)
    }

    private func reviewDay(for date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInTomorrow(date) { return "Tomorrow" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        return date.formatted(date: .abbreviated, time: .omitted)
    }
}

#Preview("Exercise Container — Dark") {
    VStack(spacing: 24) {
        ReviewExerciseContainer(title: "Practice", subtitle: "Apply the concept")
        ReviewExerciseContainer(title: "Flashcards", subtitle: "Key definitions and formulas")
    }
    .padding(20)
    .frame(maxHeight: .infinity)
    .background(RevioDesign.Colors.tabPageBackground)
    .preferredColorScheme(.dark)
}

#Preview("Exercise Container — Light") {
    ReviewExerciseContainer(title: "Practice", subtitle: "Apply the concept")
        .padding(20)
        .frame(maxHeight: .infinity)
        .background(RevioDesign.Colors.tabPageBackground)
        .preferredColorScheme(.light)
}


#Preview("Exercise Container — Highlighted") {
    ReviewExerciseContainer(
        title: "Warm Up",
        subtitle: "Get ready for further learning",
        highlighted: true
    )
    .padding(20)
    .frame(maxHeight: .infinity)
    .background(RevioDesign.Colors.tabPageBackground)
    .preferredColorScheme(.dark)
}

#Preview("Exercise Container — Overdue") {
    ReviewExerciseContainer(
        title: "Cellular Respiration",
        subtitle: "Overdue",
        subtitleAboveTitle: true,
        reviewDate: Calendar.current.date(byAdding: .day, value: -1, to: .now)
    )
    .padding(20)
    .frame(maxHeight: .infinity)
    .background(RevioDesign.Colors.tabPageBackground)
    .preferredColorScheme(.dark)
}
