import SwiftUI

/// The flame on the streak page. While lit it floats, its points sway, and droplets break off its tips.
struct IdleFlame: View {
    let isLit: Bool
    let height: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var start = Date.now

    var body: some View {
        let isMoving = isLit && !reduceMotion
        TimelineView(.animation(paused: !isMoving || scenePhase != .active)) { timeline in
            IdleFlameFrame(time: isMoving ? max(0, timeline.date.timeIntervalSince(start)) : nil, height: height)
        }
        .compositingGroup()
        .opacity(isLit ? 1 : 0.25)
        .onChange(of: isLit) { start = .now }
        .accessibilityHidden(true)
    }
}

/// The flame at one moment, or at rest without a time. Distances are fractions of its width.
struct IdleFlameFrame: View {
    let time: Double?
    let height: CGFloat

    static let floatRange = 0.12
    static let tallRise = 0.42
    private static let floatPeriod = 0.93
    private static let artwork = FlameShape.artwork

    static let innerColor = Color(red: 1, green: 225.0 / 255, blue: 148.0 / 255)

    private struct Tip {
        /// In the artwork's own coordinates.
        let point: CGPoint
        /// Seconds before the first droplet, then between droplets. Uneven, so they never fall into step.
        let delay: Double, period: Double
        /// How long each droplet lasts, and how far it gets.
        let life: Double, rise: Double
    }
    private static let outerTips = [
        Tip(point: CGPoint(x: 148, y: 0), delay: 0, period: 0.47, life: 0.32, rise: tallRise),
        Tip(point: CGPoint(x: 297, y: 110), delay: 0.31, period: 0.71, life: 0.27, rise: 0.28)
    ]
    private static let innerTips = [
        Tip(point: CGPoint(x: 164, y: 128), delay: 0.19, period: 0.61, life: 0.34, rise: tallRise),
        Tip(point: CGPoint(x: 270, y: 205), delay: 0.52, period: 0.83, life: 0.29, rise: 0.28)
    ]

    /// Starts at rest and only moves up, so it never sinks towards what is below.
    static func lift(at time: Double?) -> CGFloat {
        time.map { (1 - cos($0 / floatPeriod * 2 * .pi)) / 2 * floatRange } ?? 0
    }

    static func size(height: CGFloat) -> CGSize {
        CGSize(width: height * artwork.width / artwork.height, height: height)
    }

    var body: some View {
        let size = Self.size(height: height)
        let sway = FlameSway(time: time ?? 0)

        ZStack(alignment: .topLeading) {
            FlameShape(points: FlameShape.outer, sway: sway).fill(RevioDesign.Colors.streak)
            droplets(Self.outerTips, color: RevioDesign.Colors.streak, width: size.width)
            FlameShape(points: FlameShape.inner, sway: sway).fill(Self.innerColor)
            droplets(Self.innerTips, color: Self.innerColor, width: size.width)
        }
        .frame(width: size.width, height: size.height)
        .offset(y: -Self.lift(at: time) * size.width)
    }

    @ViewBuilder private func droplets(_ tips: [Tip], color: Color, width: CGFloat) -> some View {
        if let time {
            ForEach(tips, id: \.point.x) { tip in
                let phase = (time - tip.delay).truncatingRemainder(dividingBy: tip.period)
                if time >= tip.delay, phase < tip.life {
                    let progress = phase / tip.life
                    // Leaves from where the point was, then rises straight up.
                    let origin = FlameSway(time: time - phase).move(tip.point)
                    Capsule()
                        .fill(color)
                        .frame(width: width * 0.074, height: width * 0.122)
                        // Begins inside the tip, so it seems to grow out of the flame.
                        .offset(x: width * (origin.x / Self.artwork.width - 0.037),
                                y: width * (origin.y / Self.artwork.width + 0.01 - tip.rise * progress))
                        .opacity(min(1, (tip.life - phase) / 0.06))
                }
            }
        }
    }
}

/// Bends the flame's two points, each at its own pace. The lower part stays in place.
/// Distances are in the artwork's coordinates.
struct FlameSway {
    static let stretch = 24.0
    private static let bend = 14.0

    private let tall: CGVector
    private let short: CGVector

    init(time: Double) {
        // Grows from rest, so lighting the flame does not make it jump.
        let strength = min(time / 0.5, 1)
        func wave(_ period: Double, _ offset: Double) -> Double { sin(time / period * 2 * .pi + offset) }
        // Two uneven waves each, so the movement does not visibly repeat.
        tall = CGVector(dx: strength * Self.bend * (0.7 * wave(1.15, 0) + 0.3 * wave(0.62, 1)),
                        dy: strength * Self.stretch * (0.7 * wave(0.83, 2) + 0.3 * wave(0.47, 0)))
        short = CGVector(dx: strength * Self.bend * 1.2 * (0.7 * wave(0.94, 2.4) + 0.3 * wave(0.53, 0)),
                         dy: strength * Self.stretch * 1.4 * (0.7 * wave(0.71, 0.5) + 0.3 * wave(0.41, 2)))
    }

    func move(_ point: CGPoint) -> CGPoint {
        let up = pow(max(0, 1 - point.y / 420), 1.5)
        // Blends from the tall point on the left to the short one on the right.
        let blend = min(max((point.x - 185) / 85, 0), 1)
        let right = blend * blend * (3 - 2 * blend)
        return CGPoint(x: point.x + up * (tall.dx * (1 - right) + short.dx * right),
                       y: point.y + up * (tall.dy * (1 - right) + short.dy * right))
    }
}

/// The FlameOuter and FlameInner artwork as curves, so that it can bend.
private struct FlameShape: Shape {
    static let artwork = CGSize(width: 402, height: 594)

    /// A starting point, then two control points and an end point for each curve.
    let points: [CGPoint]
    let sway: FlameSway

    func path(in rect: CGRect) -> Path {
        let moved = points.map { point in
            let point = sway.move(point)
            return CGPoint(x: rect.minX + point.x / Self.artwork.width * rect.width,
                           y: rect.minY + point.y / Self.artwork.height * rect.height)
        }
        return Path { path in
            path.move(to: moved[0])
            for index in stride(from: 1, to: moved.count, by: 3) {
                path.addCurve(to: moved[index + 2], control1: moved[index], control2: moved[index + 1])
            }
            path.closeSubpath()
        }
    }

    static let outer: [CGPoint] = [
        CGPoint(x: 205.7, y: 594),
        CGPoint(x: 205.7, y: 594), CGPoint(x: -21.8, y: 580.6), CGPoint(x: 1.7, y: 388),
        CGPoint(x: 1.7, y: 388), CGPoint(x: 18.2, y: 263.7), CGPoint(x: 43.9, y: 207.9),
        CGPoint(x: 43.9, y: 207.9), CGPoint(x: 111, y: 0), CGPoint(x: 147.8, y: 0),
        CGPoint(x: 186.9, y: 0), CGPoint(x: 171.3, y: 11.3), CGPoint(x: 225.1, y: 149.8),
        CGPoint(x: 227.7, y: 156.5), CGPoint(x: 231.8, y: 164.1), CGPoint(x: 242.2, y: 162.3),
        CGPoint(x: 249.8, y: 161), CGPoint(x: 262.5, y: 129), CGPoint(x: 280.5, y: 116),
        CGPoint(x: 332.8, y: 78.5), CGPoint(x: 401.3, y: 330.9), CGPoint(x: 401.8, y: 371),
        CGPoint(x: 401.8, y: 371), CGPoint(x: 404.9, y: 447.9), CGPoint(x: 386.2, y: 482.8),
        CGPoint(x: 367.6, y: 517.8), CGPoint(x: 333.3, y: 590.1), CGPoint(x: 205.7, y: 594)
    ]

    static let inner: [CGPoint] = [
        CGPoint(x: 204.3, y: 546.8),
        CGPoint(x: 204.3, y: 546.8), CGPoint(x: 43.9, y: 537.4), CGPoint(x: 60.4, y: 401.6),
        CGPoint(x: 60.4, y: 401.6), CGPoint(x: 72, y: 313.8), CGPoint(x: 90.2, y: 274.5),
        CGPoint(x: 90.2, y: 274.5), CGPoint(x: 137.5, y: 127.8), CGPoint(x: 163.5, y: 127.8),
        CGPoint(x: 191, y: 127.8), CGPoint(x: 180.1, y: 135.8), CGPoint(x: 218, y: 233.5),
        CGPoint(x: 219.8, y: 238.2), CGPoint(x: 222, y: 257.4), CGPoint(x: 229.4, y: 256.1),
        CGPoint(x: 234.7, y: 255.2), CGPoint(x: 244.4, y: 218.8), CGPoint(x: 257.1, y: 209.7),
        CGPoint(x: 294, y: 183.2), CGPoint(x: 342.3, y: 361.3), CGPoint(x: 342.6, y: 389.6),
        CGPoint(x: 342.6, y: 389.6), CGPoint(x: 344.8, y: 443.8), CGPoint(x: 331.7, y: 468.4),
        CGPoint(x: 318.5, y: 493.1), CGPoint(x: 294.3, y: 544.1), CGPoint(x: 204.3, y: 546.8)
    ]
}

#if DEBUG
#Preview("Idle Flame") {
    HStack(spacing: 60) {
        IdleFlame(isLit: true, height: 154)
        IdleFlame(isLit: false, height: 154)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(RevioDesign.Colors.tabPageBackground)
    .preferredColorScheme(.dark)
}
#endif
