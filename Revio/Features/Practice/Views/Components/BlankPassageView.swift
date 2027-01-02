import SwiftUI

/// A text with blanks between its words, which wraps like a paragraph.
struct BlankPassageView<Blank: View>: View {
    /// The text before, between and after the blanks.
    let segments: [String]
    /// Every line is as tall as a filled blank, so filling one does not move the lines.
    var lineHeight = RevioDesign.Size.controlMinHeight
    var lineSpacing = RevioDesign.Spacing.small
    @ViewBuilder let blank: (Int) -> Blank

    @ScaledMetric(relativeTo: .body) private var wordSpacing: CGFloat = 5

    var body: some View {
        FlowLayout(spacing: wordSpacing, rowSpacing: lineSpacing, isCentered: false) {
            ForEach(Array(BlankPassage.units(segments).enumerated()), id: \.offset) { _, unit in
                HStack(spacing: 0) {
                    ForEach(Array(unit.enumerated()), id: \.offset) { _, part in
                        switch part {
                        case .text(let text):
                            Text(text)
                                .font(RevioDesign.Typography.exercisePassage)
                                .accessibilityHidden(true)
                        case .blank(let index):
                            blank(index)
                        }
                    }
                }
                .frame(minHeight: lineHeight)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            // Reads the text as a whole instead of word by word.
            Color.clear
                .accessibilityElement()
                .accessibilityLabel(segments.map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: " blank "))
                .accessibilitySortPriority(1)
        }
        .accessibilityElement(children: .contain)
    }
}

/// The line below an empty blank, green for the one that is filled next.
struct BlankLine: View {
    let isActive: Bool
    var bottomPadding = RevioDesign.Spacing.small

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Capsule()
            .fill(isActive ? RevioDesign.Colors.correctAnswer : ExerciseAnswerBox.neutralText(for: colorScheme))
            .frame(height: 2)
            .padding(.bottom, bottomPadding)
            .animation(.easeOut(duration: 0.15), value: isActive)
    }
}
