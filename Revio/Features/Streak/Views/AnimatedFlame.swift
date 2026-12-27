import SwiftUI

/// The streak flame. It springs up when lit, then burns like the flame on the streak page.
struct AnimatedFlame: View {
    let isLit: Bool
    /// Each change makes the flame jump a little.
    let pulse: Int
    let height: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var start = Date.now

    /// The burning starts from rest once the flame has sprung up.
    private static let entrance = 0.6

    private struct Stretch {
        var x = 1.0
        var y = 1.0
    }

    var body: some View {
        TimelineView(.animation(paused: reduceMotion || !isLit || scenePhase != .active)) { timeline in
            let time = timeline.date.timeIntervalSince(start) - Self.entrance
            IdleFlameFrame(time: isLit && !reduceMotion && time > 0 ? time : nil, height: height)
        }
        .scaleEffect(isLit || reduceMotion ? 1 : 0.3, anchor: .bottom)
        .opacity(isLit ? 1 : 0)
        .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.6, bounce: 0.4), value: isLit)
        .keyframeAnimator(initialValue: Stretch(), trigger: pulse) { [reduceMotion] content, value in
            content.scaleEffect(x: reduceMotion ? 1 : value.x, y: reduceMotion ? 1 : value.y, anchor: .bottom)
        } keyframes: { _ in
            KeyframeTrack(\.y) {
                CubicKeyframe(0.95, duration: 0.1)
                CubicKeyframe(1.08, duration: 0.18)
                SpringKeyframe(1, duration: 0.5, spring: .bouncy)
            }
            KeyframeTrack(\.x) {
                CubicKeyframe(1.04, duration: 0.1)
                CubicKeyframe(0.95, duration: 0.18)
                SpringKeyframe(1, duration: 0.5, spring: .bouncy)
            }
        }
        .onChange(of: isLit, initial: true) { start = .now }
        .accessibilityHidden(true)
    }
}
