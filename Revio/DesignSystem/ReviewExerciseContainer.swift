import SwiftUI

struct ReviewExerciseContainer: View {
    let title: String
    let subtitle: String
    var subtitleAboveTitle = false
    var highlighted = false
    var cornerRadius: CGFloat = 24
    var depth: CGFloat = 8
    var isClickable = true
    var action: () -> Void = {}

    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 46

    private let border = Color("ExerciseContainerBorder")

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        let outline = highlighted ? RevioDesign.Colors.brand : border

        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                RoundedRectangle(cornerRadius: 12)
                    .fill(highlighted ? Color.white.opacity(0.1) : Color("HomeStepSurface"))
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
            .foregroundStyle(highlighted ? Color.white : Color.primary)
            .background(highlighted ? RevioDesign.Colors.brandEdge : RevioDesign.Colors.tabPageBackground, in: shape)
            .overlay {
                shape.strokeBorder(
                    outline,
                    lineWidth: 2
                )
            }
        }
        .buttonStyle(ReviewExerciseContainerButtonStyle(
            cornerRadius: cornerRadius,
            depth: depth,
            edge: outline
        ))
        .disabled(!isClickable)
        .accessibilityRemoveTraits(isClickable ? [] : .isButton)
        .accessibilityElement(children: .combine)

    }

    private var subtitleLabel: some View {
        Text(subtitle)
            .font(.custom("Sansation-Regular", size: 15, relativeTo: .subheadline))
            .foregroundStyle(highlighted ? Color.white.opacity(0.65) : Color.secondary)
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


private struct ReviewExerciseContainerButtonStyle: ButtonStyle {
    let cornerRadius: CGFloat
    let depth: CGFloat
    let edge: Color
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(y: isEnabled && configuration.isPressed ? depth : 0)
            .background {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(edge)
                    .offset(y: depth)
            }
            .padding(.bottom, depth)
            .contentShape(RoundedRectangle(cornerRadius: cornerRadius))
    }
}
