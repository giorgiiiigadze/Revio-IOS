import SwiftUI

/// A concept's progress. Progress earned while the card is out of sight fills in once it is back.
struct ConceptProgressBar: View {
    let progress: Double
    let color: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.coversPracticeProgress) private var isCovered
    @State private var shownProgress: Double?
    @State private var isOnScreen = false
    @State private var wasHidden = false

    private struct Update: Equatable {
        let progress: Double
        let isHidden: Bool
    }

    var body: some View {
        let update = Update(progress: progress, isHidden: isCovered || !isOnScreen)

        ExerciseProgressTrack(progress: shownProgress ?? progress, fillColor: color, showsEdge: false)
            .animation(reduceMotion ? nil : ExerciseProgressTrack.fillAnimation, value: shownProgress)
            .onAppear {
                if shownProgress == nil { shownProgress = progress }
                isOnScreen = true
            }
            .onDisappear { isOnScreen = false }
            .task(id: update) {
                guard !update.isHidden else {
                    wasHidden = true
                    return
                }
                if wasHidden {
                    // Lets the page above finish closing first.
                    try? await Task.sleep(for: .milliseconds(450))
                    guard !Task.isCancelled else { return }
                    wasHidden = false
                }
                shownProgress = update.progress
            }
    }
}

#if DEBUG
#Preview("Concept Progress") {
    @Previewable @State var progress = 0.14
    @Previewable @State var isCovered = false

    VStack(spacing: RevioDesign.Spacing.section) {
        ConceptProgressBar(progress: progress, color: RevioBadgePalette.blue.base)
            .environment(\.coversPracticeProgress, isCovered)
        Button("Earn progress") { progress = progress >= 1 ? 0.14 : min(progress + 0.2, 1) }
        Toggle("Covered by a session", isOn: $isCovered)
    }
    .padding(RevioDesign.Spacing.xLarge)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(RevioDesign.Colors.tabPageBackground)
    .preferredColorScheme(.dark)
}
#endif
