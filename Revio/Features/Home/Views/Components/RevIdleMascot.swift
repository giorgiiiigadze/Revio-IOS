import SwiftUI

/// Rev resting in place: looks around once, then bobs, blinks, and glances aside.
/// Recreates the idle from RevIntroductionFull.riv, whose export includes a Rive watermark.
struct RevIdleMascot: View {
    let size: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Nobody sees the animation under a full-screen session, so it stops drawing there.
    @Environment(\.coversPracticeProgress) private var isCovered
    @State private var start = Date.now

    var body: some View {
        TimelineView(.animation(paused: reduceMotion || isCovered)) { context in
            RevFigure(size: size, pose: reduceMotion ? RevPose() : .at(context.date.timeIntervalSince(start)))
        }
    }
}

/// Rev in one pose. Animations change the pose over time.
struct RevFigure: View {
    /// Dark enough to stand out on the flame's light center.
    private static let burningEyes = Color(red: 74.0 / 255, green: 33.0 / 255, blue: 0)

    let size: CGFloat
    let pose: RevPose

    var body: some View {
        ZStack {
            body(heat: pose.heat)
                .scaleEffect(pose.body)
            eyes(Color(red: 1, green: 252.0 / 255, blue: 244.0 / 255)
                .mix(with: Self.burningEyes, by: min(1, pose.heat * 5)))
        }
        .scaleEffect(x: 1 + 0.08 * pose.squash, y: 1 - 0.12 * pose.squash, anchor: .bottom)
        .rotationEffect(.radians(pose.tilt))
        .offset(y: -pose.lift * size)
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    /// Heat glows outward from between the eyes: the flame's orange first, then its light center.
    @ViewBuilder private func body(heat: CGFloat) -> some View {
        // Reaches past the petals' tips.
        let reach = size * 1.15
        let petals = Image("RevMascotBody").resizable()

        if pose.body > 0 {
            ZStack {
                // Hidden once covered, so no blue shows around the edges.
                if heat * 1.5 < 1 {
                    petals
                }
                if heat > 0 {
                    if heat < 1 {
                        petals.renderingMode(.template)
                            .foregroundStyle(RevioDesign.Colors.streak)
                            .mask { Circle().frame(width: reach * min(1, heat * 1.5)) }
                    }
                    petals.renderingMode(.template)
                        .foregroundStyle(IdleFlameFrame.innerColor)
                        .mask { Circle().frame(width: reach * max(0, heat * 1.5 - 0.5)) }
                }
            }
            .frame(width: size, height: size)
        }
    }

    private func eyes(_ color: Color) -> some View {
        // RevMascotBody's artwork is 647.65 units wide.
        let unit = size / 647.65

        return HStack(spacing: 66.73 * unit) {
            Capsule()
            Capsule()
        }
        .foregroundStyle(color)
        .frame(width: 214.85 * unit, height: 147.79 * unit)
        .scaleEffect(y: pose.eyeOpen)
        .offset(x: pose.lookX * unit, y: (46.32 + pose.lookY) * unit)
        .frame(width: size, height: size)
    }
}

nonisolated struct RevPose {
    var lookX: CGFloat = 0
    var lookY: CGFloat = 0
    var eyeOpen: CGFloat = 1
    var tilt: CGFloat = 0
    var lift: CGFloat = 0
    /// Positive flattens Rev, negative stretches. The feet stay in place.
    var squash: CGFloat = 0
    /// How far Rev glows, from 0 at the center to 1 at the petals' tips.
    var heat: CGFloat = 0
    /// The size of the petals. The eyes keep theirs, so they can stay behind alone.
    var body: CGFloat = 1

    static func at(_ time: TimeInterval) -> Self {
        time < lookAround.duration
            ? lookAround.value(time: time)
            : idle.value(time: (time - lookAround.duration).truncatingRemainder(dividingBy: idle.duration))
    }

    /// Plays once, after Rev has landed.
    private static let lookAround = KeyframeTimeline(initialValue: Self()) {
        KeyframeTrack(\.tilt) {
            LinearKeyframe(0, duration: 1.3)
            LinearKeyframe(-0.055, duration: 0.4, timingCurve: .easeInOut)
            LinearKeyframe(0.035, duration: 0.67, timingCurve: .easeInOut)
            LinearKeyframe(0, duration: 0.43, timingCurve: .easeInOut)
        }
        KeyframeTrack(\.lookX) {
            LinearKeyframe(0, duration: 1.3)
            LinearKeyframe(-26, duration: 0.37, timingCurve: .easeInOut)
            LinearKeyframe(-26, duration: 0.33)
            LinearKeyframe(18, duration: 0.3, timingCurve: .easeInOut)
            LinearKeyframe(0, duration: 0.5, timingCurve: .easeInOut)
        }
        KeyframeTrack(\.lookY) {
            LinearKeyframe(0, duration: 1.3)
            LinearKeyframe(-12, duration: 0.4, timingCurve: .easeInOut)
            LinearKeyframe(-12, duration: 0.52)
            LinearKeyframe(0, duration: 0.58, timingCurve: .easeInOut)
        }
    }

    /// Loops: two bobs ending in a blink, then one ending in a glance aside.
    private static let idle = KeyframeTimeline(initialValue: Self()) {
        KeyframeTrack(\.lift) {
            LinearKeyframe(0.035, duration: 1.25, timingCurve: .easeInOut)
            LinearKeyframe(0, duration: 1.25, timingCurve: .easeInOut)
            LinearKeyframe(0.035, duration: 1.25, timingCurve: .easeInOut)
            LinearKeyframe(0, duration: 1.25, timingCurve: .easeInOut)
            LinearKeyframe(0.035, duration: 1.25, timingCurve: .easeInOut)
            LinearKeyframe(0, duration: 1.25, timingCurve: .easeInOut)
        }
        KeyframeTrack(\.eyeOpen) {
            LinearKeyframe(1, duration: 2.22)
            LinearKeyframe(0.08, duration: 0.08, timingCurve: .easeIn)
            LinearKeyframe(0.08, duration: 0.03)
            LinearKeyframe(1, duration: 0.17, timingCurve: .easeOut)
            LinearKeyframe(1, duration: 2.22)
            LinearKeyframe(0.08, duration: 0.08, timingCurve: .easeIn)
            LinearKeyframe(0.08, duration: 0.03)
            LinearKeyframe(1, duration: 0.17, timingCurve: .easeOut)
        }
        KeyframeTrack(\.lookX) {
            LinearKeyframe(0, duration: 5.8)
            LinearKeyframe(38, duration: 0.25, timingCurve: .easeInOut)
            LinearKeyframe(38, duration: 0.88)
            LinearKeyframe(0, duration: 0.4, timingCurve: .easeInOut)
        }
    }
}

#if DEBUG
#Preview("Rev Idle") {
    RevIdleMascot(size: 160)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RevioDesign.Colors.tabPageBackground)
        .preferredColorScheme(.dark)
}
#endif
