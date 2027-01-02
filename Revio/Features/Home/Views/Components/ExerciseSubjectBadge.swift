import SwiftUI

struct ExerciseSubjectBadge: View {

    let subject: String

    var body: some View {
        Text(subject)
            .font(.caption2.weight(.semibold))
            .multilineTextAlignment(.center)
            .padding(.horizontal, RevioDesign.Spacing.small)
            .padding(.vertical, RevioDesign.Spacing.xSmall)
            .overlay {
                Capsule()
                    .strokeBorder(.foreground.opacity(0.25), lineWidth: 1)
            }
    }
}

#if DEBUG
#Preview("Exercise Subject Badge") {
    VStack(alignment: .leading, spacing: RevioDesign.Spacing.medium) {
        ExerciseSubjectBadge(subject: "Machine Learning")
        ExerciseSubjectBadge(subject: "Calculus")
        ExerciseSubjectBadge(subject: "Biology")
        ExerciseSubjectBadge(subject: "History")
    }
        .foregroundStyle(.white)
        .padding(RevioDesign.Spacing.xxLarge)
        .background(RevioDesign.Colors.tabPageBackground)
        .preferredColorScheme(.dark)
}
#endif
