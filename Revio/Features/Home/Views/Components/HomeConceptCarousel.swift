import SwiftUI

struct HomeConceptCarousel<Card: View>: View {
    let concepts: [HomeConcept]
    @Binding var visibleConceptID: UUID?
    var showsSkeleton = false
    @ViewBuilder let card: (HomeConcept) -> Card

    @State private var usesNarrowLayout = false

    private let cardSpacing = RevioDesign.Spacing.medium
    private let horizontalInset = RevioDesign.Spacing.page
    private let neighboringCardSpace = RevioDesign.Spacing.large
    private let narrowHorizontalInset = RevioDesign.Spacing.medium
    private let narrowNeighboringCardSpace = RevioDesign.Spacing.medium
    private let skeletonHeight: CGFloat = 440

    var body: some View {
        let inset = usesNarrowLayout ? narrowHorizontalInset : horizontalInset
        let peek = usesNarrowLayout ? narrowNeighboringCardSpace : neighboringCardSpace
        // View-aligned snapping uses the leading content margin. Split the
        // extra space between both margins so the snapped card is centered.
        let snapInset = inset + (showsSkeleton || concepts.count > 1 ? peek / 2 : 0)

        VStack(spacing: RevioDesign.Spacing.large) {
            Group {
                if showsSkeleton {
                    ScrollView(.horizontal) {
                        CarouselSkeletonPulse {
                            HStack(alignment: .top, spacing: cardSpacing) {
                                ForEach(0..<3) { _ in
                                    CarouselSkeletonCard(cornerRadius: RevioDesign.Radius.card)
                                        .frame(height: skeletonHeight)
                                        .containerRelativeFrame(.horizontal)
                                }
                            }
                        }
                    }
                    .defaultScrollAnchor(.center)
                    .scrollDisabled(true)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Loading concepts")
                } else {
                    ScrollView(.horizontal) {
                        LazyHStack(alignment: .top, spacing: cardSpacing) {
                            ForEach(concepts) { concept in
                                card(concept)
                                    .containerRelativeFrame(.horizontal)
                            }
                        }
                        .scrollTargetLayout()
                    }
                    .scrollTargetBehavior(.viewAligned(limitBehavior: .alwaysByOne))
                    .scrollPosition(id: $visibleConceptID, anchor: .center)
                    .sensoryFeedback(.selection, trigger: visibleConceptID ?? concepts.first?.id) { previous, current in
                        previous != nil && current != nil
                    }
                }
            }
            .contentMargins(.horizontal, snapInset, for: .scrollContent)
            .onGeometryChange(for: Bool.self) { geometry in
                geometry.size.width <= 410
            } action: { isNarrow in
                usesNarrowLayout = isNarrow
            }
            .scrollIndicators(.hidden)

            if !showsSkeleton, concepts.count > 1 {
                let current = concepts.firstIndex { $0.id == visibleConceptID } ?? 0
                CarouselPageDots(count: concepts.count, current: current, color: concepts[current].palette.base)
            }
        }
    }
}

#if DEBUG
#Preview("Concept Carousel Skeleton") {
    HomeConceptCarousel(concepts: [], visibleConceptID: .constant(nil), showsSkeleton: true) { _ in
        EmptyView()
    }
    .padding(.vertical, RevioDesign.Spacing.large)
    .frame(maxHeight: .infinity, alignment: .top)
    .background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
    .preferredColorScheme(.dark)
}

#Preview("Home Concept Carousel") {
    @Previewable @State var visibleConceptID: UUID?
    let model = ExerciseHomeModel(samples: homePreviewExercises)

    NavigationStack {
        HomeConceptCarousel(concepts: model.concepts, visibleConceptID: $visibleConceptID) { concept in
            HomeConceptCard(concept: concept) {
                Text(concept.title)
            } session: {
                Text(concept.exercises.first(where: \.isAvailableNow)?.exercise.question ?? concept.title)
                    .padding()
            }
        }
        .padding(.vertical, RevioDesign.Spacing.large)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }
    .preferredColorScheme(.dark)
}
#endif
