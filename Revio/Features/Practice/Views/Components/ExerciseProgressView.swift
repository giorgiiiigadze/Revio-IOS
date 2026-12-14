import SwiftUI

struct ExerciseProgressView: View {
    let progress: Double
    let currentNumber: Int
    let totalCount: Int

    var body: some View {
        ExerciseProgressTrack(progress: progress)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Exercise \(currentNumber) of \(totalCount)")
            .accessibilityValue(Text(min(max(progress, 0), 1), format: .percent.precision(.fractionLength(0))))
    }
}

struct ExerciseProgressTrack: View {
    @Environment(\.colorScheme) private var colorScheme

    let progress: Double
    var fillColor = Color("GreenBase")
    var fillEdgeColor = Color(red: 0.02, green: 0.49, blue: 0.41)

    var barHeight: CGFloat = 8
    private let edgeDepth: CGFloat = 1
    private var trackColor: Color { Color(white: colorScheme == .dark ? 0.18 : 0.90) }
    private var trackEdgeColor: Color { Color(white: colorScheme == .dark ? 0.22 : 0.82) }

    var body: some View {
        GeometryReader { geometry in
            let fraction = min(max(progress, 0), 1)
            ZStack(alignment: .leading) {
                capsule(face: trackColor, edge: trackEdgeColor)

                if fraction > 0 {
                    capsule(face: fillColor, edge: fillEdgeColor)
                        .frame(width: geometry.size.width * fraction)
                }
            }
        }
        .frame(height: barHeight)
    }

    private func capsule(face: Color, edge: Color) -> some View {
        Capsule()
            .fill(edge)
            .overlay(alignment: .top) {
                Capsule()
                    .fill(face)
                    .frame(height: barHeight - edgeDepth)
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
