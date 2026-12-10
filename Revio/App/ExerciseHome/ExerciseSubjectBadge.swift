import SwiftUI

struct ExerciseSubjectBadge: View {

    let subject: String

    var body: some View {
        HStack(alignment: .center, spacing: 5) {

            Image(systemName: "graduationcap.fill")
                .font(.system(size: 11, weight: .medium))

            Text(subject)
                .font(.caption2.weight(.semibold))
        }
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
    ExerciseSubjectBadge(subject: "Machine Learning")
        .foregroundStyle(.white)
        .padding(24)
        .background(RevioDesign.Colors.tabPageBackground)
        .preferredColorScheme(.dark)
}
#endif
