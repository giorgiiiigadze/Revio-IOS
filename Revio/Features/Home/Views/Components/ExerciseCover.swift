import SwiftUI

struct ExerciseCover: View {
    static let cornerRadius = RevioDesign.Radius.cover
    static let depth = RevioDesign.Size.buttonDepth * 2

    let subject: String
    let palette: RevioBadgePalette
    let position: Int
    let count: Int

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Self.cornerRadius)
        let depth = Self.depth

        ExerciseSubjectBadge(subject: subject)
            .padding(RevioDesign.Spacing.large)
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
        palette: .blue,
        position: 2,
        count: 3
    )
    .frame(width: 310, height: 360)
    .padding(RevioDesign.Spacing.xxLarge)
    .background(RevioDesign.Colors.tabPageBackground)
    .preferredColorScheme(.dark)
}
#endif
