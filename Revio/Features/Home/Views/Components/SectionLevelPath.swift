import SwiftUI

/// A section's concepts as a winding path of levels.
struct SectionLevelPath: View {
    let section: HomeSection
    let palette: RevioBadgePalette
    let currentID: UUID?
    let selectedID: UUID?
    let onSelect: (UUID) -> Void

    private let faceWidth: CGFloat = 80
    private let sway: CGFloat = 26

    var body: some View {
        let path = section.path(currentID: currentID)

        // Rev stands above the selected level, so rows need generous spacing.
        VStack(alignment: .leading, spacing: 84) {
            ForEach(Array(path.reached.enumerated()), id: \.element.id) { index, concept in
                row(concept, position: index)
            }

            if !path.upcoming.isEmpty {
                if !path.reached.isEmpty {
                    SectionDivider(title: "Coming Up")
                }

                ForEach(Array(path.upcoming.enumerated()), id: \.element.id) { index, concept in
                    row(concept, position: path.reached.count + index)
                }
            }
        }
        .padding(.horizontal, RevioDesign.Spacing.page)
        .frame(maxWidth: 600)
        .frame(maxWidth: .infinity)
    }

    private func row(_ concept: HomeConcept, position: Int) -> some View {
        let isSelected = concept.id == selectedID
        let isDue = concept.dueCount > 0
        // Center, left, center, right, and so on.
        let offset = [0, -1, 0, 1][position % 4]

        return HStack(spacing: RevioDesign.Spacing.medium) {
            SectionLevelButton(
                title: isDue ? "\(concept.title), due for review" : concept.title,
                status: status(of: concept),
                palette: palette,
                isDue: isDue,
                isSelected: isSelected,
                faceWidth: faceWidth
            ) {
                onSelect(concept.id)
            }

            VStack(alignment: .leading, spacing: RevioDesign.Spacing.xSmall) {
                Text(concept.title)
                    .font(RevioDesign.Typography.pageTitle)
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .lineLimit(3)

                if isDue {
                    HStack(spacing: RevioDesign.Spacing.xSmall) {
                        Image(systemName: "clock.fill")
                        Text("Due for review")
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(palette.text)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture { onSelect(concept.id) }
            // The disc already reads the title and due state.
            .accessibilityHidden(true)
        }
        .padding(.leading, sway * CGFloat(1 + offset))
        .id(concept.id)
    }

    private func status(of concept: HomeConcept) -> SectionLevelButton.Status {
        if concept.isCompleted { return .completed }
        return concept.completedCount > 0 || concept.id == currentID ? .available : .upcoming
    }
}
