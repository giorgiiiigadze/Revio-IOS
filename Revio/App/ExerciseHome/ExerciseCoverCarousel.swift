import SwiftUI

struct ExerciseCoverCarousel: View {

    let exercises: [HomeExercise]
    @Binding var selectedID: UUID?
    let openDetails: (HomeExercise) -> Void
    var sessionProgress: [UUID: CoverSessionProgress] = [:]

    var showsSkeleton = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    private let spacing: CGFloat = 4
    private let peekRatio: CGFloat = 0.12
    private let neighborScale: CGFloat = 0.92
    private let neighborDropRatio: CGFloat = 0.16

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let size = CGSize(width: width, height: min(geometry.size.height, width / 0.98))
            // A layout probe can be narrower than the gaps between cards.
            if size.width.isFinite, size.height.isFinite, size.width > spacing * 2, size.height > 0 {
                carousel(in: size)
                    .frame(width: size.width, height: size.height, alignment: .top)
                    .clipped()
            }
        }
    }

    @ViewBuilder
    private func carousel(in size: CGSize) -> some View {
        let availableWidth = size.width
        let cardWidth = (availableWidth - spacing * 2) / (1 + peekRatio * 2)
        let cardHeight = size.height / (neighborScale + neighborDropRatio)
        let neighborDrop = cardHeight * neighborDropRatio
        let horizontalInset = (availableWidth - cardWidth) / 2

        if showsSkeleton {
            skeleton(width: cardWidth, height: cardHeight, neighborDrop: neighborDrop)
                .frame(width: availableWidth, height: size.height, alignment: .top)
                .clipped()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Loading exercises")
        } else {
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: spacing) {
                    ForEach(Array(exercises.enumerated()), id: \.element.id) { index, exercise in
                        ExerciseCover(
                            subject: exercise.sourceTitle,
                            position: index + 1,
                            count: exercises.count,
                            isAvailableNow: exercise.isAvailableNow,
                            sessionProgress: sessionProgress[exercise.id]
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 40))
                        .onTapGesture { openDetails(exercise) }
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { openDetails(exercise) }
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
                .frame(height: size.height, alignment: .top)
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
    }

    private func skeleton(width: CGFloat, height: CGFloat, neighborDrop: CGFloat) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
            let phase = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.6) / 1.6

            HStack(alignment: .top, spacing: spacing) {
                ForEach(0..<3) { index in
                    let isCenter = index == 1
                    skeletonCover
                        .frame(width: width, height: height)
                        .scaleEffect(isCenter ? 1 : neighborScale, anchor: .top)
                        .offset(y: isCenter ? 0 : neighborDrop)
                }
            }
            .opacity(reduceMotion ? 1 : 0.85 + 0.15 * cos(phase * 2 * .pi))
        }
    }

    private var skeletonCover: some View {
        let shape = RoundedRectangle(cornerRadius: ExerciseCover.cornerRadius)
        let face = Color(white: colorScheme == .dark ? 28.0 / 255 : 0.96)
        let detail = Color(white: colorScheme == .dark ? 48.0 / 255 : 0.88)

        return shape
            .fill(face)
            .overlay { shape.strokeBorder(detail, lineWidth: 2) }
            .background {
                shape
                    .fill(detail)
                    .offset(y: ExerciseCover.depth)
            }
            .padding(.bottom, ExerciseCover.depth)
    }

}

#if DEBUG
#Preview("Exercise Cover Skeleton") {
    ExerciseCoverCarousel(exercises: [], selectedID: .constant(nil), openDetails: { _ in }, showsSkeleton: true)
        .background(RevioDesign.Colors.tabPageBackground)
        .preferredColorScheme(.dark)
}

#Preview("Exercise Cover Carousel") {
    @Previewable @State var selectedID = homePreviewExercises.dropFirst().first?.id
    @Previewable @State var detail: HomeExercise?

    ExerciseCoverCarousel(exercises: homePreviewExercises, selectedID: $selectedID) { detail = $0 }
    .frame(maxHeight: .infinity)
    .background(
        RevioDesign.Colors.tabPageBackground
            .ignoresSafeArea()
    )
    .sheet(item: $detail) { exercise in
        ScrollView {
            Text(exercise.exercise.question)
                .font(.custom("Sansation-Regular", size: 17, relativeTo: .body))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(24)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
    }
    .preferredColorScheme(.dark)
}
#endif
