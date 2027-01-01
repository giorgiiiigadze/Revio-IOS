import SwiftUI

/// A text with several blanks that are typed, for exercises without words to choose from.
struct MultiBlankExerciseView: View {
    let segments: [String]
    @Binding var answer: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: RevioDesign.Spacing.small) {
            ForEach(segments.indices, id: \.self) { index in
                if !segments[index].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(segments[index])
                }
                if index < segments.count - 1 {
                    TextField("Blank \(index + 1)", text: binding(at: index))
                        .textFieldStyle(.roundedBorder)
                        .accessibilityLabel("Blank \(index + 1)")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func binding(at index: Int) -> Binding<String> {
        Binding(
            get: { answer.indices.contains(index) ? answer[index] : "" },
            set: { value in
                guard answer.indices.contains(index) else { return }
                answer[index] = value
            }
        )
    }
}
