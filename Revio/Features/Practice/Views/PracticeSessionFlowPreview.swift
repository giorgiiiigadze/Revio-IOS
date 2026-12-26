import SwiftUI

#if DEBUG && os(iOS)
private struct PracticeSessionFlowPreview: View {
    @State private var sample = PracticeSessionPreview()

    var body: some View {
        NavigationStack {
            NavigationLink("Start practice") {
                PracticeSessionPreviewRun(sample: $sample)
            }
            .modifier(ExercisePrimaryActionStyle())
            .padding()
            .frame(maxHeight: .infinity)
            .background(RevioDesign.Colors.exerciseSessionBackground.ignoresSafeArea())
        }
    }
}

private struct PracticeSessionPreviewRun: View {
    @Binding var sample: PracticeSessionPreview

    var body: some View {
        PracticeSessionView(auth: sample.makeAuth(), target: .concept(sample.conceptID)) {
            sample = PracticeSessionPreview()
        }
        .id(sample.conceptID)
    }
}

#Preview("Practice Session Flow — Dark") {
    PracticeSessionFlowPreview()
        .preferredColorScheme(.dark)
}

#Preview("Practice Session Flow — Light") {
    PracticeSessionFlowPreview()
        .preferredColorScheme(.light)
}
#endif
