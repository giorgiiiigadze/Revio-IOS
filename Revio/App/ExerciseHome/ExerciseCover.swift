import SwiftUI

struct ExerciseCover: View {

    let subject: String
    let position: Int
    let count: Int
    var isAvailableNow = false

    var body: some View {
        let palette = RevioBadgePalette.forBadge(subject)
        let shape = RoundedRectangle(cornerRadius: 40)
        let depth = RevioDesign.Size.buttonDepth * 2

        VStack(alignment: .leading) {

            ExerciseSubjectBadge(subject: subject)

            Spacer()

            if isAvailableNow {
                Label("Due for review", systemImage: "clock.fill")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
            }
        }
        .padding(18)
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity,
            alignment: .topLeading
        )
        .foregroundStyle(palette.foreground)
        .background(palette.base, in: shape)
        .background {
            shape
                .fill(palette.dark)
                .offset(y: depth)
        }
        .padding(.bottom, depth)
    }
}

#if DEBUG
#Preview("Exercise Cover") {
    ExerciseCover(
        subject: "Machine Learning",
        position: 2,
        count: 3
    )
    .frame(width: 310, height: 360)
    .padding(24)
    .background(RevioDesign.Colors.tabPageBackground)
    .preferredColorScheme(.dark)
}
#endif
