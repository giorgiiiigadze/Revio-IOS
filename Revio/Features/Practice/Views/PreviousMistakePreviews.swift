import SwiftUI

#if DEBUG && os(iOS)
/// The page for redoing mistakes, with sample questions. Not connected to real sessions yet.
/// It starts over after the last question or when closed.
private struct PreviousMistakePreview: View {
    private static let mistakes: [PracticeSessionPreview.Kind] = [.multipleChoice, .selectAll, .typedBlank]
    @State private var sample = PracticeSessionPreview(mistakes: mistakes)

    var body: some View {
        NavigationStack {
            PracticeSessionView(auth: sample.makeAuth(), target: .concept(sample.conceptID), isRedo: true) {
                sample = PracticeSessionPreview(mistakes: Self.mistakes)
            }
            .id(sample.conceptID)
        }
    }
}

#Preview("Previous Mistake — Dark") { PreviousMistakePreview().preferredColorScheme(.dark) }
#Preview("Previous Mistake — Light") { PreviousMistakePreview().preferredColorScheme(.light) }
#endif
