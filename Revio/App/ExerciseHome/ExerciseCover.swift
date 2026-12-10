import SwiftUI

struct ExerciseCover: View {

    let subject: String
    let position: Int
    let count: Int

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 50)
        let depth = RevioDesign.Size.buttonDepth * 2

        VStack(alignment: .leading) {

            ExerciseSubjectBadge(subject: subject)

            Spacer()
        }
        .padding(18)
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity,
            alignment: .topLeading
        )
        .foregroundStyle(RevioDesign.Colors.onAction)
        .background(RevioDesign.Colors.action, in: shape)
        .background {
            shape
                .fill(RevioDesign.Colors.actionEdge)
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
