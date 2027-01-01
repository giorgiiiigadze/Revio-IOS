import SwiftUI

/// Makes a graded answer react: it springs up under a shine when it is right, and gives a low, shaking hop when it is wrong.
struct AnswerReaction: ViewModifier {
    enum Style {
        /// A small word tile, which jumps high.
        case tile
        /// A box as wide as the page, which jumps less.
        case box
        /// An answer choice: as wide as a box, but it jumps and sparkles like a tile. A wrong one only shakes a little.
        case choice
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Seconds between one tile's jump and the next.
    static let stagger = 0.03

    /// Nil until the answer is graded.
    let isCorrect: Bool?
    var style = Style.tile
    var delay = 0.0
    let cornerRadius: CGFloat
    /// The height of the raised edge below the face, which the shine leaves out.
    var depth: CGFloat = 0

    func body(content: Content) -> some View {
        // Zero keeps the answer still, also when the grade is cleared for the next exercise.
        let end = isCorrect == nil || reduceMotion ? 0 : delay + AnswerPose.duration

        content.keyframeAnimator(initialValue: 0.0, trigger: isCorrect) { answer, time in
            AnswerReactionFrame(answer: answer, isCorrect: isCorrect, time: time - delay, style: style,
                                cornerRadius: cornerRadius, depth: depth)
        } keyframes: { _ in
            MoveKeyframe(0)
            LinearKeyframe(end, duration: max(end, 0.01))
        }
    }
}

/// One moment of the reaction, `time` seconds after it began.
struct AnswerReactionFrame<Answer: View>: View {
    @Environment(\.colorScheme) private var colorScheme

    let answer: Answer
    let isCorrect: Bool?
    let time: Double
    let style: AnswerReaction.Style
    let cornerRadius: CGFloat
    let depth: CGFloat

    var body: some View {
        let isMoving = time > 0 && time < AnswerPose.duration
        let pose = isMoving ? AnswerPose.at(time, isCorrect: isCorrect, style: style) : AnswerPose()

        answer
            .background {
                // Boxes are see-through, so this keeps the empty place from showing through them.
                if isMoving, style != .tile {
                    RoundedRectangle(cornerRadius: cornerRadius).fill(RevioDesign.Colors.exerciseSessionBackground)
                }
            }
            .overlay {
                if isMoving, pose.shine > 0 {
                    AnswerShine(pose: pose, isTile: style == .tile)
                        .foregroundStyle(shineColor)
                        .clipShape(RoundedRectangle(cornerRadius: max(cornerRadius - 4, 0)))
                        // A thin gap keeps the shine off the outline.
                        .padding(4)
                        .padding(.bottom, depth)
                        // Lightens the face but leaves the brighter letters as they are.
                        .blendMode(style == .tile && colorScheme == .dark ? .lighten : .normal)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .visualEffect { content, geometry in
                content
                    .scaleEffect(x: 1 + pose.widen / max(geometry.size.width, 1),
                                 y: 1 + pose.grow / max(geometry.size.height, 1), anchor: .bottom)
                    .offset(x: pose.shift, y: -pose.lift)
            }
            .background {
                // The empty place the answer jumps out of.
                if isMoving, pose.lift > 5 || (pose.lift > 0 && time > 0.15) {
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(Color(white: colorScheme == .dark ? 0.23 : 0.88))
                        .padding(.horizontal, 1)
                        .accessibilityHidden(true)
                }
            }
    }

    private var shineColor: Color {
        switch (style, colorScheme) {
        case (.tile, .dark): Color(white: 0.37)
        case (_, .dark): .white.opacity(0.24)
        // White would not show on the light answers.
        default: RevioDesign.Colors.correctAnswer.opacity(0.25)
        }
    }
}

/// Distances are in points, so short and long answers change shape by the same amount.
nonisolated struct AnswerPose {
    static let duration = 0.62

    var lift: CGFloat = 0
    var widen: CGFloat = 0
    var grow: CGFloat = 0
    var shift: CGFloat = 0
    /// The shine's front edge crosses the answer from 0 to 1, and its back edge follows `shineWidth` later.
    var shine: CGFloat = 0
    var shineWidth: CGFloat = 1
    var lowerStar: CGFloat = 0
    var upperStar: CGFloat = 0

    static func at(_ time: Double, isCorrect: Bool?, style: AnswerReaction.Style) -> Self {
        switch (isCorrect, style) {
        case (true?, .tile): tile.value(time: time)
        case (true?, .box): box.value(time: time)
        case (true?, .choice): choice(time)
        case (false?, .choice): gentleShake.value(time: time)
        case (false?, _): shake.value(time: time)
        case (nil, _): Self()
        }
    }

    /// The tile's jump, lower so that it only just reaches the choice above.
    private static func choice(_ time: Double) -> Self {
        var pose = tile.value(time: time)
        pose.lift *= 0.6
        pose.grow *= 0.6
        pose.widen *= 1.4
        // Larger than on a tile, to suit the larger box.
        pose.lowerStar *= 1.3
        pose.upperStar *= 1.3
        return pose
    }

    /// Squash, spring up, hang under the shine, drop, and one small second bounce.
    private static let tile = KeyframeTimeline(initialValue: Self()) {
        KeyframeTrack(\.lift) {
            LinearKeyframe(0, duration: 0.063)
            LinearKeyframe(4, duration: 0.017)
            LinearKeyframe(19, duration: 0.017)
            LinearKeyframe(23.5, duration: 0.016)
            LinearKeyframe(27, duration: 0.037, timingCurve: .easeOut)
            LinearKeyframe(27.5, duration: 0.13)
            LinearKeyframe(22, duration: 0.05, timingCurve: .easeIn)
            LinearKeyframe(13, duration: 0.033)
            LinearKeyframe(5, duration: 0.017)
            LinearKeyframe(3.5, duration: 0.017)
            LinearKeyframe(7, duration: 0.016)
            LinearKeyframe(11, duration: 0.057, timingCurve: .easeOut)
            LinearKeyframe(10.5, duration: 0.035)
            LinearKeyframe(0, duration: 0.07, timingCurve: .easeIn)
        }
        KeyframeTrack(\.widen) {
            LinearKeyframe(7, duration: 0.05, timingCurve: .easeOut)
            LinearKeyframe(7, duration: 0.013)
            LinearKeyframe(0, duration: 0.017)
            LinearKeyframe(-11, duration: 0.017)
            LinearKeyframe(-5, duration: 0.016)
            LinearKeyframe(0, duration: 0.037, timingCurve: .easeOut)
            LinearKeyframe(0, duration: 0.196)
            LinearKeyframe(2, duration: 0.034)
            LinearKeyframe(0, duration: 0.05)
        }
        KeyframeTrack(\.grow) {
            LinearKeyframe(-18, duration: 0.05, timingCurve: .easeOut)
            LinearKeyframe(-18, duration: 0.013)
            LinearKeyframe(-6, duration: 0.017)
            LinearKeyframe(4, duration: 0.017)
            LinearKeyframe(0, duration: 0.053, timingCurve: .easeOut)
            LinearKeyframe(0, duration: 0.18)
            LinearKeyframe(4, duration: 0.033)
            LinearKeyframe(-4, duration: 0.017)
            LinearKeyframe(0, duration: 0.05)
        }
        KeyframeTrack(\.shine) {
            LinearKeyframe(0, duration: 0.095)
            LinearKeyframe(1, duration: 0.17)
            LinearKeyframe(2, duration: 0.1)
            // Stays above zero while the last star is still there.
        }
        KeyframeTrack(\.lowerStar) {
            LinearKeyframe(0, duration: 0.095)
            LinearKeyframe(1, duration: 0.06)
            LinearKeyframe(1, duration: 0.2)
            LinearKeyframe(0, duration: 0.05)
        }
        KeyframeTrack(\.upperStar) {
            LinearKeyframe(0, duration: 0.24)
            LinearKeyframe(1, duration: 0.05)
            LinearKeyframe(1, duration: 0.07)
            LinearKeyframe(0, duration: 0.07)
        }
    }

    private static let box = KeyframeTimeline(initialValue: Self(shineWidth: 0.35)) {
        KeyframeTrack(\.lift) {
            LinearKeyframe(0, duration: 0.11)
            LinearKeyframe(6, duration: 0.04)
            LinearKeyframe(9, duration: 0.07, timingCurve: .easeOut)
            LinearKeyframe(6.5, duration: 0.06, timingCurve: .easeInOut)
            LinearKeyframe(6, duration: 0.09)
            LinearKeyframe(0, duration: 0.16, timingCurve: .easeIn)
        }
        KeyframeTrack(\.widen) {
            LinearKeyframe(18, duration: 0.07, timingCurve: .easeOut)
            LinearKeyframe(9, duration: 0.05)
            LinearKeyframe(-7, duration: 0.03)
            LinearKeyframe(-20, duration: 0.07, timingCurve: .easeOut)
            LinearKeyframe(0, duration: 0.09, timingCurve: .easeInOut)
        }
        KeyframeTrack(\.grow) {
            LinearKeyframe(-5, duration: 0.07, timingCurve: .easeOut)
            LinearKeyframe(0, duration: 0.05)
            LinearKeyframe(6, duration: 0.08, timingCurve: .easeOut)
            LinearKeyframe(0, duration: 0.1, timingCurve: .easeInOut)
        }
        KeyframeTrack(\.shine) {
            LinearKeyframe(0, duration: 0.12)
            LinearKeyframe(1.35, duration: 0.45)
        }
    }

    /// A small shake from side to side that stays on the ground.
    private static let gentleShake = KeyframeTimeline(initialValue: Self()) {
        KeyframeTrack(\.shift) {
            CubicKeyframe(-5, duration: 0.06)
            CubicKeyframe(4, duration: 0.08)
            CubicKeyframe(-2.5, duration: 0.08)
            CubicKeyframe(0, duration: 0.08)
        }
    }

    /// Starts like the right answer's jump, but barely gets up, shakes its head and drops flat.
    private static let shake = KeyframeTimeline(initialValue: Self()) {
        KeyframeTrack(\.lift) {
            LinearKeyframe(0, duration: 0.063)
            LinearKeyframe(10, duration: 0.07, timingCurve: .easeOut)
            LinearKeyframe(10, duration: 0.2)
            LinearKeyframe(0, duration: 0.08, timingCurve: .easeIn)
        }
        KeyframeTrack(\.widen) {
            LinearKeyframe(6, duration: 0.05, timingCurve: .easeOut)
            LinearKeyframe(6, duration: 0.013)
            LinearKeyframe(-3, duration: 0.035)
            LinearKeyframe(0, duration: 0.035)
            LinearKeyframe(0, duration: 0.28)
            LinearKeyframe(5, duration: 0.04, timingCurve: .easeOut)
            LinearKeyframe(0, duration: 0.11, timingCurve: .easeOut)
        }
        KeyframeTrack(\.grow) {
            LinearKeyframe(-14, duration: 0.05, timingCurve: .easeOut)
            LinearKeyframe(-14, duration: 0.013)
            LinearKeyframe(2, duration: 0.035)
            LinearKeyframe(0, duration: 0.035)
            LinearKeyframe(0, duration: 0.28)
            LinearKeyframe(-9, duration: 0.04, timingCurve: .easeOut)
            LinearKeyframe(0, duration: 0.11, timingCurve: .easeOut)
        }
        KeyframeTrack(\.shift) {
            LinearKeyframe(0, duration: 0.1)
            CubicKeyframe(-5, duration: 0.05)
            CubicKeyframe(5, duration: 0.075)
            CubicKeyframe(-4, duration: 0.07)
            CubicKeyframe(0, duration: 0.06)
        }
    }
}

/// A slanted band with hard edges, and two small stars that light up as it passes.
private struct AnswerShine: Shape {
    let pose: AnswerPose
    let isTile: Bool

    nonisolated func path(in rect: CGRect) -> Path {
        let slant = min(rect.height * (isTile ? 0.8 : 1.7), rect.width)
        func edge(_ progress: CGFloat) -> CGFloat {
            rect.minX - slant + (rect.width + slant) * min(max(progress, 0), 1)
        }
        let front = edge(pose.shine), back = edge(pose.shine - pose.shineWidth)

        var path = Path()
        if front > back {
            path.addLines([
                CGPoint(x: back + slant, y: rect.minY), CGPoint(x: front + slant, y: rect.minY),
                CGPoint(x: front, y: rect.maxY), CGPoint(x: back, y: rect.maxY)
            ])
            path.closeSubpath()
        }
        // Joined rather than added, so a star inside the band does not cut a hole in it.
        path = path.union(.star(at: CGPoint(x: rect.maxX - 10, y: rect.maxY - 9), radius: 5.5 * pose.lowerStar))
        return path.union(.star(at: CGPoint(x: rect.minX + 9, y: rect.minY + 9), radius: 6 * pose.upperStar))
    }
}

extension Path {
    /// A star with four points and curved sides.
    nonisolated static func star(at center: CGPoint, radius: CGFloat) -> Path {
        Path { path in
            guard radius > 0.1 else { return }
            let points = [CGPoint(x: 0, y: -1), CGPoint(x: 1, y: 0), CGPoint(x: 0, y: 1), CGPoint(x: -1, y: 0)]
                .map { CGPoint(x: center.x + $0.x * radius, y: center.y + $0.y * radius) }
            path.move(to: points[3])
            for point in points { path.addQuadCurve(to: point, control: center) }
            path.closeSubpath()
        }
    }
}
