import SwiftUI

/// Rev beside the streak flame. Rev hops in and looks up at it, leaps into flame when today
/// fills in, then keeps burning alongside it.
struct BurningRev: View {
    let hasArrived: Bool
    let isTodayFilled: Bool
    /// The height of Rev's own flame.
    let height: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var arrival: Date?
    @State private var ignition: Date?

    /// Fills the lower part of the flame without covering its edge.
    static let revSize = 0.47

    var body: some View {
        TimelineView(.animation(paused: reduceMotion || !hasArrived || scenePhase != .active)) { timeline in
            let date = timeline.date
            let pose = reduceMotion ? .burning : pose(at: date)
            let burning = reduceMotion ? nil : ignition.map { date.timeIntervalSince($0) - BurningRevPose.swayStart }
            let flameTime = burning.flatMap { $0 > 0 ? $0 : nil }
            // Rev floats with the flame.
            let float = IdleFlameFrame.lift(at: flameTime)
                * IdleFlameFrame.size(height: height).width

            ZStack(alignment: .bottom) {
                if pose.flameHeight > 0 {
                    IdleFlameFrame(time: flameTime, height: height)
                        .scaleEffect(x: pose.flameWidth, y: pose.flameHeight, anchor: .bottom)
                }

                RevFigure(size: height * Self.revSize, pose: pose.rev)
                    .offset(x: pose.x * height, y: -pose.rise * height - float)
                    .opacity(pose.opacity)
            }
            .scaleEffect(x: 1 + 0.08 * pose.squash, y: 1 - 0.12 * pose.squash, anchor: .bottom)
            .offset(y: -pose.lift * height)
        }
        // Without motion, Rev and its flame fade in together.
        .opacity(reduceMotion && !isTodayFilled ? 0 : 1)
        .animation(reduceMotion ? .easeOut(duration: 0.2) : nil, value: isTodayFilled)
        .onChange(of: hasArrived, initial: true) { if hasArrived { arrival = .now } }
        .onChange(of: isTodayFilled, initial: true) { if isTodayFilled { ignition = .now } }
        .accessibilityHidden(true)
    }

    private func pose(at date: Date) -> BurningRevPose {
        .at(arrival: arrival.map { date.timeIntervalSince($0) }, ignition: ignition.map { date.timeIntervalSince($0) })
    }
}

/// Distances are fractions of the height of Rev's flame. `rev` moves Rev alone, the rest moves both.
nonisolated struct BurningRevPose {
    var rev = RevPose()
    var x: CGFloat = Self.startX
    /// How far the fire holds Rev above the ground.
    var rise: CGFloat = 0
    var opacity: Double = 0
    var lift: CGFloat = 0
    var squash: CGFloat = 0
    /// Scales of Rev's own flame, which grows up from the ground. Hidden at 0.
    var flameWidth: CGFloat = 0
    var flameHeight: CGFloat = 0

    /// Outside the left edge of a phone.
    private static let startX: CGFloat = -1.06
    /// Seconds from today's circle filling until Rev bursts into flame.
    private static let burst = 0.5
    /// When the grown flame starts to sway.
    static let swayStart = 1.0

    /// Looking up at the big flame, which is to the right.
    private static let landed = Self(rev: RevPose(lookX: 66, lookY: -112), x: 0, opacity: 1)
    static let burning = Self(rev: RevPose(lookY: -46, heat: 1, body: 0), x: 0, rise: 0.12, opacity: 1,
                              flameWidth: 1, flameHeight: 1)

    /// Seconds since each step began, or nil before it.
    static func at(arrival: TimeInterval?, ignition: TimeInterval?) -> Self {
        guard let ignition else { return arriving.value(time: min(max(arrival ?? 0, 0), arriving.duration)) }
        if ignition < igniting.duration { return igniting.value(time: max(ignition, 0)) }
        return resting.value(time: (ignition - igniting.duration).truncatingRemainder(dividingBy: resting.duration))
    }

    /// Two hops in from the side. Rev only travels while in the air, and ends looking up at the flame.
    private static let arriving = KeyframeTimeline(initialValue: Self()) {
        KeyframeTrack(\.opacity) {
            LinearKeyframe(1, duration: 0.08)
        }
        KeyframeTrack(\.x) {
            LinearKeyframe(-0.48, duration: 0.28)
            LinearKeyframe(-0.48, duration: 0.07)
            LinearKeyframe(0, duration: 0.26)
        }
        KeyframeTrack(\.rev.lift) {
            LinearKeyframe(0.55, duration: 0.14, timingCurve: .circularEaseOut)
            LinearKeyframe(0, duration: 0.14, timingCurve: .circularEaseIn)
            LinearKeyframe(0, duration: 0.07)
            LinearKeyframe(0.42, duration: 0.13, timingCurve: .circularEaseOut)
            LinearKeyframe(0, duration: 0.13, timingCurve: .circularEaseIn)
        }
        KeyframeTrack(\.rev.squash) {
            LinearKeyframe(-0.5, duration: 0.26)
            LinearKeyframe(1, duration: 0.07, timingCurve: .easeOut)
            LinearKeyframe(-0.6, duration: 0.09, timingCurve: .easeInOut)
            LinearKeyframe(-0.3, duration: 0.18)
            LinearKeyframe(1.2, duration: 0.08, timingCurve: .easeOut)
            LinearKeyframe(-0.25, duration: 0.09, timingCurve: .easeInOut)
            LinearKeyframe(0, duration: 0.07, timingCurve: .easeInOut)
        }
        KeyframeTrack(\.rev.tilt) {
            LinearKeyframe(0.14, duration: 0.22)
            LinearKeyframe(0.05, duration: 0.11, timingCurve: .easeInOut)
            LinearKeyframe(0.11, duration: 0.14, timingCurve: .easeInOut)
            LinearKeyframe(0, duration: 0.14, timingCurve: .easeInOut)
        }
        KeyframeTrack(\.rev.lookX) {
            LinearKeyframe(62, duration: 0.1)
            LinearKeyframe(62, duration: 0.5)
            LinearKeyframe(66, duration: 0.18, timingCurve: .easeInOut)
        }
        KeyframeTrack(\.rev.lookY) {
            LinearKeyframe(0, duration: 0.6)
            LinearKeyframe(-112, duration: 0.18, timingCurve: .easeInOut)
        }
    }

    /// One move: Rev glances down at today's circle, crouches while glowing from the inside, then leaps
    /// and bursts into flame. The petals melt into its light center, and the eyes stay.
    private static let igniting = KeyframeTimeline(initialValue: landed) {
        KeyframeTrack(\.rev.heat) {
            // Waits until the eyes are centered and squeezed.
            LinearKeyframe(0, duration: 0.29)
            LinearKeyframe(1, duration: burst - 0.31, timingCurve: .easeIn)
        }
        KeyframeTrack(\.rev.body) {
            LinearKeyframe(1, duration: burst)
            LinearKeyframe(0.6, duration: 0.14, timingCurve: .easeInOut)
            MoveKeyframe(0)
        }
        KeyframeTrack(\.flameHeight) {
            LinearKeyframe(0, duration: burst - 0.02)
            // Starts out hidden behind Rev.
            MoveKeyframe(0.42)
            LinearKeyframe(1.16, duration: 0.17, timingCurve: .easeOut)
            LinearKeyframe(0.94, duration: 0.18, timingCurve: .easeInOut)
            LinearKeyframe(1, duration: 0.16, timingCurve: .easeInOut)
        }
        KeyframeTrack(\.flameWidth) {
            LinearKeyframe(0, duration: burst - 0.02)
            MoveKeyframe(0.5)
            LinearKeyframe(0.94, duration: 0.15, timingCurve: .easeOut)
            LinearKeyframe(1.04, duration: 0.18, timingCurve: .easeInOut)
            LinearKeyframe(1, duration: 0.18, timingCurve: .easeInOut)
        }
        KeyframeTrack(\.rise) {
            LinearKeyframe(0, duration: burst - 0.02)
            LinearKeyframe(0.15, duration: 0.17, timingCurve: .easeOut)
            LinearKeyframe(0.12, duration: 0.2, timingCurve: .easeInOut)
        }
        KeyframeTrack(\.lift) {
            LinearKeyframe(0, duration: burst)
            LinearKeyframe(0.34, duration: 0.2, timingCurve: .circularEaseOut)
            LinearKeyframe(0, duration: 0.18, timingCurve: .circularEaseIn)
            LinearKeyframe(0, duration: 0.08)
            LinearKeyframe(0.13, duration: 0.13, timingCurve: .circularEaseOut)
            LinearKeyframe(0, duration: 0.12, timingCurve: .circularEaseIn)
        }
        KeyframeTrack(\.squash) {
            LinearKeyframe(0, duration: 0.18)
            LinearKeyframe(1.6, duration: burst - 0.2, timingCurve: .easeInOut)
            LinearKeyframe(-0.8, duration: 0.09, timingCurve: .easeOut)
            LinearKeyframe(0, duration: 0.31, timingCurve: .easeInOut)
            LinearKeyframe(1, duration: 0.07, timingCurve: .easeOut)
            LinearKeyframe(-0.4, duration: 0.1, timingCurve: .easeInOut)
            LinearKeyframe(0, duration: 0.17, timingCurve: .easeInOut)
            LinearKeyframe(0.5, duration: 0.07, timingCurve: .easeOut)
            LinearKeyframe(0, duration: 0.16, timingCurve: .easeInOut)
        }
        KeyframeTrack(\.rev.tilt) {
            LinearKeyframe(0, duration: burst)
            LinearKeyframe(-0.14, duration: 0.18, timingCurve: .easeInOut)
            LinearKeyframe(0, duration: 0.24, timingCurve: .easeInOut)
        }
        KeyframeTrack(\.rev.eyeOpen) {
            LinearKeyframe(1, duration: 0.18)
            // Squeezed almost shut while crouching, then wide open in the air.
            LinearKeyframe(0.2, duration: 0.12, timingCurve: .easeInOut)
            LinearKeyframe(0.2, duration: burst - 0.3)
            LinearKeyframe(1.25, duration: 0.12, timingCurve: .easeOut)
            LinearKeyframe(1.25, duration: 0.62)
            LinearKeyframe(0.08, duration: 0.07, timingCurve: .easeIn)
            LinearKeyframe(1, duration: 0.14, timingCurve: .easeOut)
        }
        KeyframeTrack(\.rev.lookX) {
            LinearKeyframe(30, duration: 0.1, timingCurve: .easeInOut)
            LinearKeyframe(30, duration: 0.07)
            LinearKeyframe(0, duration: 0.12, timingCurve: .easeInOut)
        }
        KeyframeTrack(\.rev.lookY) {
            LinearKeyframe(60, duration: 0.1, timingCurve: .easeInOut)
            LinearKeyframe(60, duration: 0.07)
            LinearKeyframe(-46, duration: 0.12, timingCurve: .easeInOut)
        }
    }

    /// Loops: admires the big flame, then looks around, blinking on each way back.
    private static let resting = KeyframeTimeline(initialValue: burning) {
        KeyframeTrack(\.rev.lookX) {
            LinearKeyframe(0, duration: 1.5)
            LinearKeyframe(66, duration: 0.24, timingCurve: .easeInOut)
            LinearKeyframe(66, duration: 0.8)
            LinearKeyframe(0, duration: 0.24, timingCurve: .easeInOut)
            LinearKeyframe(0, duration: 1.7)
            LinearKeyframe(-58, duration: 0.24, timingCurve: .easeInOut)
            LinearKeyframe(-58, duration: 0.8)
            LinearKeyframe(0, duration: 0.24, timingCurve: .easeInOut)
        }
        KeyframeTrack(\.rev.lookY) {
            LinearKeyframe(-46, duration: 1.5)
            LinearKeyframe(-112, duration: 0.24, timingCurve: .easeInOut)
            LinearKeyframe(-112, duration: 0.8)
            LinearKeyframe(-46, duration: 0.24, timingCurve: .easeInOut)
        }
        KeyframeTrack(\.rev.eyeOpen) {
            LinearKeyframe(1, duration: 2.56)
            LinearKeyframe(0.08, duration: 0.08, timingCurve: .easeIn)
            LinearKeyframe(1, duration: 0.14, timingCurve: .easeOut)
            LinearKeyframe(1, duration: 2.76)
            LinearKeyframe(0.08, duration: 0.08, timingCurve: .easeIn)
            LinearKeyframe(1, duration: 0.14, timingCurve: .easeOut)
        }
    }
}
