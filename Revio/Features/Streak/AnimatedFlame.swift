import SwiftUI

/// The streak flame. It springs up when lit, then keeps burning gently.
struct AnimatedFlame: View {
    let isLit: Bool
    /// Each change makes the flame jump a little.
    let pulse: Int
    let height: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var start = Date.now

    private struct Stretch {
        var x = 1.0
        var y = 1.0
    }

    var body: some View {
        TimelineView(.animation(paused: reduceMotion || !isLit || scenePhase != .active)) { timeline in
            let time = reduceMotion || !isLit ? 0 : max(0, timeline.date.timeIntervalSince(start))
            // The burning fades in once the entrance has settled.
            let strength = min(max(time - 0.8, 0), 1)

            ZStack {
                // The two parts move out of step, so the loop never looks mechanical.
                layer("FlameOuter", delay: 0,
                      stretch: 1 + 0.018 * strength * sin(time * 2.7),
                      sway: 1.1 * strength * sin(time * 1.7))
                layer("FlameInner", delay: 0.12,
                      stretch: 1 + 0.04 * strength * sin(time * 3.9 + 1),
                      sway: 1.8 * strength * sin(time * 2.3 + 2))
            }
        }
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
        .frame(height: height)
        .onChange(of: isLit, initial: true) { start = .now }
        .accessibilityHidden(true)
    }

    private func layer(_ name: String, delay: Double, stretch: Double, sway: Double) -> some View {
        Image(name)
            .resizable()
            .scaledToFit()
            .scaleEffect(y: stretch, anchor: .bottom)
            .rotationEffect(.degrees(sway), anchor: .bottom)
            .scaleEffect(isLit || reduceMotion ? 1 : 0.3, anchor: .bottom)
            .opacity(isLit ? 1 : 0)
            .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.6, bounce: 0.4).delay(delay), value: isLit)
    }
}
