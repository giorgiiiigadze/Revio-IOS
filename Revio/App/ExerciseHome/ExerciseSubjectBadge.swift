import SwiftUI

struct ExerciseSubjectBadge: View {

    let subject: String

    var body: some View {
        Text(subject)
            .font(.caption2.weight(.semibold))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .overlay {
                Capsule()
                    .strokeBorder(.foreground.opacity(0.25), lineWidth: 1)
            }
    }
}

#if DEBUG
#Preview("Exercise Subject Badge") {
    VStack(alignment: .leading, spacing: 12) {
        ExerciseSubjectBadge(subject: "Machine Learning")
        ExerciseSubjectBadge(subject: "Calculus")
        ExerciseSubjectBadge(subject: "Biology")
        ExerciseSubjectBadge(subject: "History")
    }
        .foregroundStyle(.white)
        .padding(24)
        .background(RevioDesign.Colors.tabPageBackground)
        .preferredColorScheme(.dark)
}
#endif
