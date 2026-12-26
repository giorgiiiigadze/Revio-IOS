import SwiftUI

/// Rev resting in place: looks around once, then bobs, blinks, and glances aside.
/// Recreates the idle from RevIntroductionFull.riv, whose export includes a Rive watermark.
struct RevIdleMascot: View {
    let size: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date.now

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            RevFigure(size: size, pose: reduceMotion ? RevIdlePose() : .at(context.date.timeIntervalSince(start)))
        }
    }
}

/// Rev holding still with eyes raised.
struct RevLookingUp: View {
    let size: CGFloat

    var body: some View {
        RevFigure(size: size, pose: RevIdlePose(lookY: -120))
    }
}

private struct RevFigure: View {
    let size: CGFloat
    let pose: RevIdlePose

    var body: some View {
        // RevMascotBody's artwork is 647.65 units wide.
        let unit = size / 647.65

        return ZStack {
            Image("RevMascotBody")
                .resizable()
                .scaledToFit()

            HStack(spacing: 66.73 * unit) {
                Capsule()
                Capsule()
            }
            .foregroundStyle(Color(red: 1, green: 252.0 / 255, blue: 244.0 / 255))
            .frame(width: 214.85 * unit, height: 147.79 * unit)
            .scaleEffect(y: pose.eyeOpen)
            .offset(x: pose.lookX * unit, y: (46.32 + pose.lookY) * unit)
        }
        .rotationEffect(.radians(pose.tilt))
        .offset(y: -pose.lift * size)
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

nonisolated private struct RevIdlePose {
    var lookX: CGFloat = 0
    var lookY: CGFloat = 0
    var eyeOpen: CGFloat = 1
    var tilt: CGFloat = 0
    var lift: CGFloat = 0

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
