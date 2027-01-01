import SwiftUI

/// The bonus coin on its way from the feedback panel to the brain in the header.
struct BonusCoinFlight: Equatable {
    /// Long enough to see the coin pop in and read the amount.
    static let wait = 0.95
    static let duration = 0.6
    /// Between two points filling the brain after the coin lands.
    static let pointInterval = 0.13

    /// The coin's place in the panel, in global coordinates.
    let start: CGRect
}

/// A correct bonus answer, and how much of its XP has reached the brain.
struct BonusReward {
    /// The attempt that earned it.
    let id: UUID
    let points: Int
    var hasDeparted = false
    var landed = 0
}

struct BonusCoinFlightView: View {
    let flight: BonusCoinFlight
    /// The brain's center, in global coordinates.
    let target: CGPoint

    @State private var hasStarted = false

    private struct Pose {
        var progress: CGFloat = 0
        var scale: CGFloat = 1
        var turn = 0.0
    }

    var body: some View {
        GeometryReader { geometry in
            let origin = geometry.frame(in: .global).origin
            let start = CGPoint(x: flight.start.midX - origin.x, y: flight.start.midY - origin.y)
            let end = CGPoint(x: target.x - origin.x, y: target.y - origin.y)

            Image("XPCoin")
                .resizable()
                .scaledToFit()
                .frame(height: flight.start.height)
                .keyframeAnimator(initialValue: Pose(), trigger: hasStarted) { coin, pose in
                    coin
                        .rotationEffect(.degrees(pose.turn))
                        .scaleEffect(pose.scale)
                        .position(Self.point(at: pose.progress, from: start, to: end))
                } keyframes: { _ in
                    KeyframeTrack(\.progress) {
                        LinearKeyframe(0, duration: BonusCoinFlight.duration * 0.15)
                        LinearKeyframe(1, duration: BonusCoinFlight.duration * 0.85, timingCurve: .easeIn)
                    }
                    KeyframeTrack(\.scale) {
                        LinearKeyframe(1.3, duration: BonusCoinFlight.duration * 0.25, timingCurve: .easeOut)
                        LinearKeyframe(0.6, duration: BonusCoinFlight.duration * 0.75, timingCurve: .easeIn)
                    }
                    KeyframeTrack(\.turn) {
                        LinearKeyframe(-20, duration: BonusCoinFlight.duration * 0.3, timingCurve: .easeOut)
                        LinearKeyframe(15, duration: BonusCoinFlight.duration * 0.7)
                    }
                }
        }
        .onAppear { hasStarted = true }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Bows out to the left, because the brain is almost straight above the coin.
    private nonisolated static func point(at progress: CGFloat, from start: CGPoint, to end: CGPoint) -> CGPoint {
        let bend = CGPoint(x: min(start.x, end.x) - 110, y: (start.y + end.y) / 2)
        let rest = 1 - progress
        return CGPoint(
            x: rest * rest * start.x + 2 * rest * progress * bend.x + progress * progress * end.x,
            y: rest * rest * start.y + 2 * rest * progress * bend.y + progress * progress * end.y
        )
    }
}
