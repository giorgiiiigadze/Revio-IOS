import SwiftUI

struct ExerciseProgressView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let progress: Double
    let currentNumber: Int
    let totalCount: Int

    var body: some View {
        ExerciseProgressTrack(
            progress: progress,
            fillColor: RevioDesign.Colors.exerciseProgressFill,
            fillEdgeColor: RevioDesign.Colors.exerciseProgressEdge
        )
            .animation(reduceMotion ? nil : ExerciseProgressTrack.fillAnimation, value: progress)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Exercise \(currentNumber) of \(totalCount)")
            .accessibilityValue(Text(min(max(progress, 0), 1), format: .percent.precision(.fractionLength(0))))
    }
}

struct ExerciseProgressTrack: View {
    static let fillAnimation = Animation.easeInOut(duration: 0.4)

    @Environment(\.colorScheme) private var colorScheme

    let progress: Double
    var fillColor = RevioDesign.Colors.brand
    var fillEdgeColor = RevioDesign.Colors.brandEdge
    var barHeight: CGFloat = 8
    var showsEdge = true

    private let edgeDepth: CGFloat = 1
    private var trackColor: Color {
        colorScheme == .dark ? Color(white: 0.18) : RevioDesign.Colors.lightProgressTrack
    }
    private var trackEdgeColor: Color { Color(white: colorScheme == .dark ? 0.22 : 0.82) }

    var body: some View {
        GeometryReader { geometry in
            let fraction = min(max(progress, 0), 1)
            ZStack(alignment: .leading) {
                capsule(face: trackColor, edge: trackEdgeColor)

                capsule(face: fillColor, edge: fillEdgeColor)
                    .frame(width: geometry.size.width * fraction)
                    .clipped()
            }
        }
        .frame(height: barHeight)
    }

    private func capsule(face: Color, edge: Color) -> some View {
        Capsule()
            .fill(showsEdge ? edge : face)
            .overlay(alignment: .top) {
                if showsEdge {
                    Capsule()
                        .fill(face)
                        .frame(height: barHeight - edgeDepth)
                }
            }
    }
}

#if DEBUG
#Preview("Exercise Progress") {
    ExerciseProgressView(progress: 0.74, currentNumber: 8, totalCount: 10)
        .padding(.horizontal, 20)
        .frame(height: 54)
        .background(RevioDesign.Colors.background)
        .preferredColorScheme(.dark)
}
#endif
