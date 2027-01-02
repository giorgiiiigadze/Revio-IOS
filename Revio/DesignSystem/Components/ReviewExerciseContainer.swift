import SwiftUI

struct ReviewExerciseContainer: View {
    enum StrokeStyle {
        case standard
        case gradient
    }

    let title: String
    let subtitle: String
    var subtitleAboveTitle = false
    var highlighted = false
    var cornerRadius = RevioDesign.Radius.xLarge
    var depth: CGFloat = 8
    var isClickable = true
    var reviewDate: Date? = nil
    var strokeStyle: StrokeStyle = .standard
    var badge: String? = nil
    var action: () -> Void = {}

    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 46

    private let border = Color("ExerciseContainerBorder")
    private let overdueRed = RevioDesign.Colors.incorrectAnswerBorder

    private static let strokeGradient = LinearGradient(
        colors: [
            Color(red: 0.46, green: 0.57, blue: 0.99),
            Color(red: 0.75, green: 0.55, blue: 0.97),
            Color(red: 0.96, green: 0.62, blue: 0.72),
            Color(red: 1, green: 0.80, blue: 0.29)
        ],
        startPoint: .leading,
        endPoint: .trailing
    )

    private var isOverdue: Bool {
        guard let reviewDate else { return false }
        return reviewDate < Calendar.current.startOfDay(for: .now)
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        let outline = isOverdue ? overdueRed.opacity(0.2) : (highlighted ? RevioDesign.Colors.brand : border)
        let stroke = strokeStyle == .gradient
            ? AnyShapeStyle(Self.strokeGradient)
            : AnyShapeStyle(outline)
        let edge = strokeStyle == .gradient
            ? stroke
            : AnyShapeStyle(isOverdue ? overdueRed.opacity(0.36) : outline)

        Button(action: action) {
            HStack(alignment: .top, spacing: RevioDesign.Spacing.medium) {
                RoundedRectangle(cornerRadius: RevioDesign.Radius.medium)
                    .fill(isOverdue ? Color.primary.opacity(0.08) : Color("HomeStepSurface"))
                    .frame(width: iconSize, height: iconSize)
                    .accessibilityHidden(true)
    
                VStack(alignment: .leading, spacing: RevioDesign.Spacing.xSmall) {
                    if subtitleAboveTitle { subtitleRow }
                    Text(title)
                        .font(.custom("Sansation-Bold", size: 17, relativeTo: .headline))
                    if !subtitleAboveTitle { subtitleRow }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(RevioDesign.Spacing.large)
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
                shape.strokeBorder(stroke, lineWidth: 2)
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

    @ViewBuilder
    private var subtitleRow: some View {
        if let badge {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: RevioDesign.Spacing.small) {
                    subtitleLabel.fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 0)
                    badgeLabel(badge)
                }

                VStack(alignment: .leading, spacing: RevioDesign.Spacing.xSmall) {
                    badgeLabel(badge)
                    subtitleLabel
                }
            }
        } else {
            subtitleLabel
        }
    }

    private func badgeLabel(_ badge: String) -> some View {
        Text(badge)
            .font(.custom("Sansation-Bold", size: 11, relativeTo: .caption))
            .foregroundStyle(.black)
            .padding(.horizontal, RevioDesign.Spacing.small)
            .padding(.vertical, RevioDesign.Spacing.xSmall)
            .background(Self.strokeGradient, in: Capsule())
    }

    private var subtitleLabel: some View {
        Group {
            if let reviewDate {
                if isOverdue {
                    Text(Calendar.current.isDateInYesterday(reviewDate) ? "Due yesterday" : "Due \(reviewDay(for: reviewDate))")
                } else {
                    HStack(spacing: RevioDesign.Spacing.small) {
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
    VStack(spacing: RevioDesign.Spacing.xxLarge) {
        ReviewExerciseContainer(title: "Practice", subtitle: "Apply the concept")
        ReviewExerciseContainer(title: "Flashcards", subtitle: "Key definitions and formulas")
    }
    .padding(RevioDesign.Spacing.xLarge)
    .frame(maxHeight: .infinity)
    .background(RevioDesign.Colors.tabPageBackground)
    .preferredColorScheme(.dark)
}

#Preview("Exercise Container — Light") {
    ReviewExerciseContainer(title: "Practice", subtitle: "Apply the concept")
        .padding(RevioDesign.Spacing.xLarge)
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
    .padding(RevioDesign.Spacing.xLarge)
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
    .padding(RevioDesign.Spacing.xLarge)
    .frame(maxHeight: .infinity)
    .background(RevioDesign.Colors.tabPageBackground)
    .preferredColorScheme(.dark)
}

#Preview("Exercise Container — Gradient Stroke") {
    ReviewExerciseContainer(
        title: "What is the derivative of x²?",
        subtitle: "Machine Learning",
        subtitleAboveTitle: true,
        strokeStyle: .gradient,
        badge: "Recommended"
    )
    .padding(RevioDesign.Spacing.xLarge)
    .frame(maxHeight: .infinity)
    .background(RevioDesign.Colors.tabPageBackground)
    .preferredColorScheme(.dark)
}
