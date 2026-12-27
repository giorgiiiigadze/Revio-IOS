import SwiftUI

/// Moves a finished exercise out to the left while the next one comes in from the right.
struct ExerciseSlide: Transition {
    static let animation = Animation.smooth(duration: 0.3)

    let width: CGFloat
    /// Fades in place instead when Reduce Motion is on.
    let reduceMotion: Bool

    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .offset(x: reduceMotion ? 0 : -phase.value * width)
            .opacity(reduceMotion && !phase.isIdentity ? 0 : 1)
            // A tap on the exercise that is leaving must not act on the next one.
            .allowsHitTesting(phase.isIdentity)
    }
}
