import SwiftUI

struct ExerciseProgressView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let progress: Double
    let currentNumber: Int
    let totalCount: Int
    var combo = 0
    /// The attempt that was just answered correctly, while its feedback is on screen.
    var correctAttempt: UUID?
    /// Orange, for a round of earlier mistakes.
    var isRedo = false

    var body: some View {
        let isOnFire = combo >= Combo.strikeEvery

        ExerciseProgressTrack(
            progress: progress,
            fillColor: isOnFire ? RevioDesign.Colors.comboFill : fillColor,
            fillEdgeColor: isOnFire ? RevioDesign.Colors.comboEdge
                : isRedo ? RevioDesign.Colors.mistakeEdge : RevioDesign.Colors.exerciseProgressEdge,
            // As tall as the close icon beside it.
            barHeight: 14
        )
            // The sparkles start just before the bar grows into them.
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.3).delay(0.1), value: progress)
            .modifier(ComboBarEffects(progress: progress, step: 1 / Double(max(totalCount, 1)),
                                      isOnFire: isOnFire, correctAttempt: correctAttempt, sparkColor: fillColor))
            .overlay(alignment: .topLeading) {
                ZStack {
                    if correctAttempt != nil, combo >= Combo.shownFrom {
                        Text("Combo x\(combo)")
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .textCase(.uppercase)
                            .tracking(0.4)
                            .foregroundStyle(isOnFire ? RevioDesign.Colors.comboFill : RevioDesign.Colors.correctAnswer)
                            .transition(.opacity)
                    }
                }
                .fixedSize()
                .offset(x: 14, y: -16)
                .animation(.easeOut(duration: 0.12), value: correctAttempt)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Exercise \(currentNumber) of \(totalCount)")
            .accessibilityValue(accessibilityValue)
    }

    private var fillColor: Color {
        isRedo ? RevioDesign.Colors.mistake : RevioDesign.Colors.exerciseProgressFill
    }

    private var accessibilityValue: Text {
        let percent = min(max(progress, 0), 1).formatted(.percent.precision(.fractionLength(0)))
        return combo >= Combo.shownFrom ? Text("\(percent), \(combo) correct in a row") : Text(percent)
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
