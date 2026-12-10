import SwiftUI

struct ExerciseCoverCarousel: View {

    let exercises: [HomeExercise]
    @Binding var selectedID: UUID?
    let select: (UUID) -> Void

    private let spacing: CGFloat = 4
    private let peekRatio: CGFloat = 0.12
    private let neighborScale: CGFloat = 0.92
    private let neighborDropRatio: CGFloat = 0.16

    var body: some View {
        GeometryReader { geometry in

            let availableWidth = geometry.size.width
            let cardHeight = geometry.size.height / (neighborScale + neighborDropRatio)
            let neighborDrop = cardHeight * neighborDropRatio

            let cardWidth =
                (availableWidth - spacing * 2)
                / (1 + peekRatio * 2)

            let horizontalInset =
                (availableWidth - cardWidth) / 2

            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: spacing) {
                    ForEach(Array(exercises.enumerated()), id: \.element.id) { index, exercise in
                        Button {
                            select(exercise.id)
                        } label: {
                            ExerciseCover(
                                subject: exercise.sourceTitle,
                                position: index + 1,
                                count: exercises.count
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(exercise.exercise.question)
                        .accessibilityAddTraits(exercise.id == selectedID ? .isSelected : [])
                        .frame(width: cardWidth, height: cardHeight)
                        .scrollTransition(
                            .interactive,
                            axis: .horizontal
                        ) { content, phase in
                            content
                                .scaleEffect(
                                    phase.isIdentity ? 1 : neighborScale,
                                    anchor: .top
                                )
                                .offset(
                                    y: phase.isIdentity ? 0 : neighborDrop
                                )
                        }
                        .id(exercise.id)
                    }
                }
                .scrollTargetLayout()
                .frame(height: geometry.size.height, alignment: .top)
            }
            .contentMargins(
                .horizontal,
                horizontalInset,
                for: .scrollContent
            )
            .scrollTargetBehavior(.viewAligned(limitBehavior: .alwaysByOne))
            .scrollPosition(id: $selectedID, anchor: .center)
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
        }
        .aspectRatio(0.98, contentMode: .fit)
    }
}

#if DEBUG
#Preview("Exercise Cover Carousel") {
    @Previewable @State var selectedID = homePreviewExercises.dropFirst().first?.id

    ExerciseCoverCarousel(exercises: homePreviewExercises, selectedID: $selectedID) { id in
        withAnimation { selectedID = id }
    }
    .frame(maxHeight: .infinity)
    .background(
        RevioDesign.Colors.tabPageBackground
            .ignoresSafeArea()
    )
    .preferredColorScheme(.dark)
}
#endif
