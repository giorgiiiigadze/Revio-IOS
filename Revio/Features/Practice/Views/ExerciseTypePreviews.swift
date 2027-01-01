import SwiftUI

#if DEBUG && os(iOS)
/// One exercise on the real practice page. Closing it starts it over.
private struct ExerciseTypePreview: View {
    let kind: PracticeSessionPreview.Kind
    @State private var sample: PracticeSessionPreview

    init(_ kind: PracticeSessionPreview.Kind) {
        self.kind = kind
        _sample = State(initialValue: PracticeSessionPreview(only: kind))
    }

    var body: some View {
        NavigationStack {
            PracticeSessionView(auth: sample.makeAuth(), target: .concept(sample.conceptID)) {
                sample = PracticeSessionPreview(only: kind)
            }
            .id(sample.conceptID)
        }
        .preferredColorScheme(.dark)
    }
}

#Preview("1. Multiple Choice") { ExerciseTypePreview(.multipleChoice) }
#Preview("2. Select All") { ExerciseTypePreview(.selectAll) }
#Preview("3. Fill in the Blank") { ExerciseTypePreview(.typedBlank) }
#Preview("4. Word Pieces") { ExerciseTypePreview(.wordPieces) }
#Preview("5. Multi Blank") { ExerciseTypePreview(.multiBlank) }
#Preview("6. Matching") { ExerciseTypePreview(.matching) }
#Preview("7. Ordering") { ExerciseTypePreview(.ordering) }
#Preview("8. Flashcard") { ExerciseTypePreview(.flashcard) }
#Preview("9. Active Recall") { ExerciseTypePreview(.activeRecall) }
#endif
