import SwiftUI

nonisolated enum RevMood {
    case happy, determined, curious, excited, sleepy
}

nonisolated struct RevReaction: Equatable {
    var count = 0
    var mood = RevMood.happy
}

// Plays one short reaction per picked answer. The live Rive eyes are covered
// by matching SwiftUI eyes while it runs.
struct RevAnswerReaction: ViewModifier {
    let reaction: RevReaction
    let isActive: Bool
    let size: CGFloat

    nonisolated private struct Pose {
        var eyeCover: CGFloat = 0
        var lookX: CGFloat = 0
        var lookY: CGFloat = 0
        var eyeOpen: CGFloat = 1
        var tilt: CGFloat = 0
        var squash: CGFloat = 0
        var lift: CGFloat = 0
    }

    func body(content: Content) -> some View {
        let motion = RevMotion.motion(for: reaction.mood)

        content.keyframeAnimator(initialValue: Pose(), trigger: reaction) { mascot, animatedPose in
            let pose = isActive ? animatedPose : Pose()
            mascot
                .overlay {
                    if pose.eyeCover > 0.5 {
                        eyes(pose)
                    }
                }
                .scaleEffect(x: 1 + 0.08 * pose.squash, y: 1 - 0.12 * pose.squash, anchor: .bottom)
                .rotationEffect(.degrees(pose.tilt))
                .offset(y: -pose.lift)
        } keyframes: { _ in
            KeyframeTrack(\.eyeCover) {
                MoveKeyframe(1)
                LinearKeyframe(1, duration: motion.duration)
                MoveKeyframe(0)
            }
            KeyframeTrack(\.lookX) { Self.keyframes(motion.lookX) }
            KeyframeTrack(\.lookY) { Self.keyframes(motion.lookY) }
            KeyframeTrack(\.eyeOpen) { Self.keyframes(motion.eyeOpen) }
            KeyframeTrack(\.tilt) { Self.keyframes(motion.tilt) }
            KeyframeTrack(\.squash) { Self.keyframes(motion.squash) }
            KeyframeTrack(\.lift) { Self.keyframes(motion.lift) }
        }
    }

    @KeyframeTrackContentBuilder<CGFloat>
    private static func keyframes(_ steps: [RevMotion.Step]) -> some KeyframeTrackContent<CGFloat> {
        for step in steps {
            if step.holds {
                LinearKeyframe(step.value, duration: step.duration)
            } else {
                CubicKeyframe(step.value, duration: step.duration)
            }
        }
    }

    nonisolated private func eyes(_ pose: Pose) -> some View {
        // Same artwork units as StaticIntroductionMascot's compact pose.
        let unit = size / 647.65

        return ZStack {
            Color("LaunchBlue")
                .frame(width: 290 * unit, height: 230 * unit)

            HStack(spacing: 66.73 * unit) {
                Capsule()
                Capsule()
            }
            .foregroundStyle(Color(red: 1, green: 252.0 / 255, blue: 244.0 / 255))
            .frame(width: 214.85 * unit, height: 147.79 * unit)
            .scaleEffect(y: pose.eyeOpen)
            .offset(x: 34 * unit * pose.lookX, y: 40 * unit * pose.lookY)
        }
        .offset(y: 46.32 * unit)
    }
}

// Every track starts and must end at rest: 0, or 1 for eyeOpen.
nonisolated private struct RevMotion {
    struct Step {
        let value: CGFloat
        let duration: Double
        var holds = false

        static func to(_ value: CGFloat, _ duration: Double) -> Step { Step(value: value, duration: duration) }
        static func hold(_ value: CGFloat, _ duration: Double) -> Step { Step(value: value, duration: duration, holds: true) }
    }

    var lookX: [Step] = [.hold(0, 0.1)]
    var lookY: [Step] = [.hold(0, 0.1)]
    var eyeOpen: [Step] = [.hold(1, 0.1)]
    var tilt: [Step] = [.hold(0, 0.1)]
    var squash: [Step] = [.hold(0, 0.1)]
    var lift: [Step] = [.hold(0, 0.1)]

    var duration: Double {
        [lookX, lookY, eyeOpen, tilt, squash, lift]
            .map { $0.reduce(0) { $0 + $1.duration } }
            .max() ?? 0
    }

    static func motion(for mood: RevMood) -> RevMotion {
        switch mood {
        case .happy: happy
        case .determined: determined
        case .curious: curious
        case .excited: excited
        case .sleepy: sleepy
        }
    }

    // Glance at the answers, blink, hop.
    private static let happy = RevMotion(
        lookX: [.to(1, 0.14), .hold(1, 0.3), .to(0, 0.16)],
        lookY: [.to(1, 0.14), .hold(1, 0.3), .to(0, 0.16)],
        eyeOpen: [.hold(1, 0.26), .to(0.1, 0.07), .to(1, 0.1)],
        squash: [.hold(0, 0.4), .to(1, 0.09), .to(-0.5, 0.1), .to(0, 0.13), .to(0.6, 0.08), .to(0, 0.12)],
        lift: [.hold(0, 0.48), .to(9, 0.12), .to(0, 0.12)]
    )

    // Squint, then one firm nod.
    private static let determined = RevMotion(
        lookY: [.hold(0, 0.28), .to(1.2, 0.12), .hold(1.2, 0.12), .to(0, 0.16)],
        eyeOpen: [.to(0.42, 0.14), .hold(0.42, 0.74), .to(1, 0.14)],
        squash: [.hold(0, 0.2), .to(-0.4, 0.1), .to(1.3, 0.1), .hold(1.3, 0.12), .to(0, 0.18)],
        lift: [.hold(0, 0.2), .to(3, 0.1), .to(-2, 0.1), .hold(-2, 0.12), .to(0, 0.18)]
    )

    // Look one way, then the other, tilting along.
    private static let curious = RevMotion(
        lookX: [.to(-1.6, 0.16), .hold(-1.6, 0.2), .to(1.6, 0.22), .hold(1.6, 0.3), .to(0, 0.18)],
        eyeOpen: [.hold(1, 0.4), .to(0.1, 0.07), .to(1.1, 0.1), .hold(1.1, 0.3), .to(1, 0.12)],
        tilt: [.to(-9, 0.2), .hold(-9, 0.16), .to(12, 0.24), .hold(12, 0.26), .to(0, 0.22)]
    )

    // Wide eyes and two hops.
    private static let excited = RevMotion(
        lookY: [.to(-0.5, 0.12), .hold(-0.5, 0.72), .to(0, 0.14)],
        eyeOpen: [.to(1.2, 0.1), .hold(1.2, 0.74), .to(1, 0.14)],
        squash: [.to(1, 0.12), .to(-0.7, 0.1), .to(0, 0.14), .to(1, 0.09), .to(-0.7, 0.1), .to(0, 0.14), .to(0.7, 0.09), .to(0, 0.14)],
        lift: [.hold(0, 0.12), .to(14, 0.13), .to(0, 0.13), .hold(0, 0.07), .to(11, 0.12), .to(0, 0.12)]
    )

    // Eyes droop, nearly shut, then Rev wakes back up.
    private static let sleepy = RevMotion(
        lookY: [.to(1, 0.5), .hold(1, 0.65), .to(0, 0.2)],
        eyeOpen: [.to(0.4, 0.4), .hold(0.4, 0.12), .to(0.08, 0.28), .hold(0.08, 0.35), .to(1, 0.2)],
        tilt: [.hold(0, 0.2), .to(8, 0.6), .hold(8, 0.35), .to(0, 0.22)],
        squash: [.hold(0, 0.2), .to(0.7, 0.6), .hold(0.7, 0.35), .to(-0.3, 0.12), .to(0, 0.14)]
    )
}
