import SwiftUI

struct HomeConceptCarousel<Card: View>: View {
    let concepts: [HomeConcept]
    @Binding var visibleConceptID: UUID?
    var showsSkeleton = false
    @ViewBuilder let card: (HomeConcept) -> Card

    @State private var usesNarrowLayout = false

    private let cardSpacing: CGFloat = 12
    private let horizontalInset: CGFloat = 21
    private let neighboringCardSpace: CGFloat = 16
    private let narrowHorizontalInset: CGFloat = 12
    private let narrowNeighboringCardSpace: CGFloat = 12
    private let skeletonHeight: CGFloat = 440

    var body: some View {
        let inset = usesNarrowLayout ? narrowHorizontalInset : horizontalInset
        let peek = usesNarrowLayout ? narrowNeighboringCardSpace : neighboringCardSpace

        Group {
            if showsSkeleton {
                ScrollView(.horizontal) {
                    CarouselSkeletonPulse {
                        HStack(alignment: .top, spacing: cardSpacing) {
                            ForEach(0..<3) { _ in
                                CarouselSkeletonCard(cornerRadius: 28)
                                    .frame(height: skeletonHeight)
                                    .containerRelativeFrame(.horizontal) { width, _ in
                                        max(0, width - peek)
                                    }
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
                                .containerRelativeFrame(.horizontal) { width, _ in
                                    max(0, width - (concepts.count > 1 ? peek : 0))
                                }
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
        .contentMargins(.horizontal, inset, for: .scrollContent)
        .onGeometryChange(for: Bool.self) { geometry in
            geometry.size.width <= 410
        } action: { isNarrow in
            usesNarrowLayout = isNarrow
        }
        .scrollIndicators(.hidden)
    }
}

#if DEBUG
#Preview("Concept Carousel Skeleton") {
    HomeConceptCarousel(concepts: [], visibleConceptID: .constant(nil), showsSkeleton: true) { _ in
        EmptyView()
    }
    .padding(.vertical, 16)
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
            } review: {
                Text(concept.exercises.first(where: \.isAvailableNow)?.exercise.question ?? concept.title)
                    .padding()
            }
        }
        .padding(.vertical, 16)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }
    .preferredColorScheme(.dark)
}
#endif
