import SwiftUI

/// What the combo adds to the progress bar: sparkles for a right answer, electricity as the bar turns gold,
/// a shimmer while it stays gold, and rubble when the combo is lost.
struct ComboBarEffects: ViewModifier {
    let progress: Double
    /// How much one answer adds to the bar.
    let step: Double
    let isOnFire: Bool
    let correctAttempt: UUID?
    var sparkColor = RevioDesign.Colors.exerciseProgressFill

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var event: Event?

    private struct Event: Equatable {
        let kind: ComboBarFrame.Kind
        let start = Date.now
    }

    func body(content: Content) -> some View {
        let isStill = reduceMotion || scenePhase != .active || (event == nil && !isOnFire)

        TimelineView(.animation(paused: isStill)) { timeline in
            let time = event.map { timeline.date.timeIntervalSince($0.start) } ?? 0
            let clock = isOnFire && !isStill ? timeline.date.timeIntervalSinceReferenceDate : nil

            content
                .background { layer(.behind, time: time, clock: clock) }
                .overlay { layer(.inFront, time: time, clock: clock) }
        }
        .onChange(of: correctAttempt) {
            // Turning gold has its own effect.
            if correctAttempt != nil, event?.kind != .ignite { play(.sparkle) }
        }
        .onChange(of: isOnFire) { play(isOnFire ? .ignite : .crumble) }
        .task(id: event) {
            guard let current = event else { return }
            try? await Task.sleep(for: .seconds(ComboBarFrame.duration))
            if event == current { event = nil }
        }
    }

    private func play(_ kind: ComboBarFrame.Kind) {
        if !reduceMotion { event = Event(kind: kind) }
    }

    private func layer(_ layer: ComboBarFrame.Layer, time: Double, clock: Double?) -> some View {
        ComboBarFrame(layer: layer, kind: event?.kind, time: time, clock: clock, progress: progress, step: step,
                      sparkColor: sparkColor)
            // Room for what flies off the bar.
            .padding(-ComboBarFrame.margin)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// One moment of the effects on one side of the bar.
struct ComboBarFrame: View {
    enum Kind { case sparkle, ignite, crumble }
    enum Layer { case behind, inFront }

    static let duration = 1.0
    static let margin: CGFloat = 28

    let layer: Layer
    /// Nil between answers.
    let kind: Kind?
    /// Seconds since the last answer.
    let time: Double
    /// Runs while the bar is gold.
    let clock: Double?
    let progress: Double
    let step: Double
    var sparkColor = RevioDesign.Colors.exerciseProgressFill

    var body: some View {
        Canvas { context, size in
            let bar = CGRect(origin: .zero, size: size).insetBy(dx: Self.margin, dy: Self.margin)
            let fill = CGRect(x: bar.minX, y: bar.minY, width: bar.width * min(max(progress, 0), 1), height: bar.height)

            switch (kind, layer) {
            case (.sparkle, .inFront): drawSparkles(in: context, bar: bar)
            case (.ignite, .behind): drawElectricity(in: context, fill: fill)
            case (.ignite, .inFront): drawArcs(in: context, fill: fill)
            case (.crumble, .inFront): drawRubble(in: context, fill: fill)
            default: break
            }
            if let clock, layer == .inFront, kind != .ignite { drawShimmer(in: context, fill: fill, clock: clock) }
        }
    }

    /// Squares that wait ahead of the bar's old end and drift apart as it grows.
    private func drawSparkles(in context: GraphicsContext, bar: CGRect) {
        let age = time - 0.08
        guard age > 0, age < 0.5 else { return }
        let end = CGPoint(x: bar.minX + bar.width * max(progress - step, 0), y: bar.midY)
        let squares: [(x: CGFloat, y: CGFloat, size: CGFloat, angle: Double)] = [
            (14, -12, 5, 25), (26, -8, 4.5, -20), (33, -3, 3, 10), (29, 8, 6.5, 30), (10, 11, 4, 5)
        ]
        let spread = 0.85 + 0.4 * CGFloat(age / 0.5)
        let color = clock == nil ? sparkColor : RevioDesign.Colors.comboFill

        for (index, square) in squares.enumerated() {
            var spark = context
            spark.opacity = min(1, max(0, (0.5 - age - 0.03 * Double(index % 3)) / 0.22))
            spark.translateBy(x: end.x + square.x * spread, y: end.y + square.y * spread)
            spark.rotate(by: .degrees(square.angle + age * 60))
            let side = square.size
            spark.fill(Path(roundedRect: CGRect(x: -side / 2, y: -side / 2, width: side, height: side), cornerRadius: side * 0.25),
                       with: .color(color))
        }
    }

    /// A ragged glow around the filled part that settles onto it.
    private func drawElectricity(in context: GraphicsContext, fill: CGRect) {
        guard time < 0.8 else { return }
        let strength = CGFloat(1 - time / 0.8)
        let frame = Int(time / 0.06)
        let count = max(Int(fill.width / 14), 2)
        // It runs along the bar from the start.
        let reach = min(time / 0.12, 1)

        func edge(_ side: CGFloat, seed: Int) -> [CGPoint] {
            (0...count).map { index in
                let noise = ComboNoise.value(index + seed, frame)
                return CGPoint(x: fill.minX + fill.width * reach * CGFloat(index) / CGFloat(count),
                               y: fill.midY + side * (fill.height / 2 + strength * (1.5 + 5.5 * noise)))
            }
        }
        var glow = Path()
        glow.move(to: CGPoint(x: fill.minX - 3 * strength, y: fill.midY))
        for point in edge(-1, seed: 0) { glow.addLine(to: point) }
        glow.addLine(to: CGPoint(x: fill.minX + fill.width * reach + 4 * strength, y: fill.midY))
        for point in edge(1, seed: 50).reversed() { glow.addLine(to: point) }
        glow.closeSubpath()
        context.fill(glow, with: .color(RevioDesign.Colors.comboLightning))
    }

    /// Two loose arcs over the bar, and golden stars where the lightning hits its end.
    private func drawArcs(in context: GraphicsContext, fill: CGRect) {
        guard time < 0.7 else { return }
        let fade = CGFloat(1 - time / 0.7)
        let sway = CGFloat(Int(time / 0.08) % 3 - 1) * 2
        let middle = fill.minX + fill.width * 0.42

        for side: CGFloat in [-1, 1] {
            var arc = Path()
            arc.addLines([
                CGPoint(x: middle - 14 + side * 8, y: fill.midY + side * 4),
                CGPoint(x: middle - 7 + side * 8 + sway, y: fill.midY + side * 14),
                CGPoint(x: middle + 5 + side * 8, y: fill.midY + side * 16),
                CGPoint(x: middle + 14 + side * 8 - sway, y: fill.midY + side * 3)
            ])
            context.stroke(arc, with: .color(RevioDesign.Colors.comboLightning),
                           style: StrokeStyle(lineWidth: 0.8 + 3 * fade, lineCap: .round, lineJoin: .miter))
        }

        let stars: [(x: CGFloat, y: CGFloat, radius: CGFloat)] = [(-34, 13, 4), (6, 18, 7), (18, 9, 4.5)]
        var sky = context
        sky.opacity = Double(min(1, fade * 1.6))
        for star in stars {
            let drift = 1 + 0.35 * (1 - fade)
            let center = CGPoint(x: fill.maxX + star.x * drift, y: fill.midY + star.y * drift)
            sky.fill(.star(at: center, radius: star.radius * CGFloat(min(time / 0.08, 1))), with: .color(RevioDesign.Colors.comboFill))
        }
    }

    /// A light that crosses the gold every three seconds, with a small arc behind it.
    private func drawShimmer(in context: GraphicsContext, fill: CGRect, clock: Double) {
        let phase = clock.truncatingRemainder(dividingBy: 3)
        guard phase < 1.1, fill.width > 0 else { return }
        let width: CGFloat = 46
        let x = fill.minX - width + (fill.width + 2 * width) * CGFloat(phase / 1.1)

        var light = context
        light.clip(to: Path(roundedRect: fill, cornerRadius: fill.height / 2))
        light.fill(Path(CGRect(x: x - width / 2, y: fill.minY, width: width, height: fill.height)),
                   with: .linearGradient(Gradient(colors: [.white.opacity(0), .white.opacity(0.55), .white.opacity(0)]),
                                         startPoint: CGPoint(x: x - width / 2, y: 0), endPoint: CGPoint(x: x + width / 2, y: 0)))

        guard phase > 0.35, phase < 0.75, fill.width > 40 else { return }
        let age = CGFloat((phase - 0.35) / 0.4)
        let start = fill.minX + fill.width * (0.2 + 0.5 * ComboNoise.value(3, Int(clock / 3)))
        var arc = Path()
        arc.addLines([
            CGPoint(x: start, y: fill.minY + 1), CGPoint(x: start + 5, y: fill.minY - 6),
            CGPoint(x: start + 14, y: fill.minY - 5), CGPoint(x: start + 18, y: fill.maxY)
        ])
        // Runs along its own line and leaves the way it came.
        context.stroke(arc.trimmedPath(from: max(0, 2 * age - 1), to: min(1, 2 * age)),
                       with: .color(RevioDesign.Colors.comboLightning), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
    }

    /// The gold breaks off as gray stones, which rest for a moment and fall.
    private func drawRubble(in context: GraphicsContext, fill: CGRect) {
        let stones: [(x: CGFloat, y: CGFloat, size: CGFloat)] = [
            (0, 3, 6.5), (0.06, 0, 9), (0.26, -3, 5.5), (0.4, 3, 5.5), (0.6, 0, 9.5),
            (0.74, 2, 5.5), (0.86, -3, 5.5), (1, 4, 9), (1.13, 0, 8.5)
        ]
        for (index, stone) in stones.enumerated() {
            let age = time - 0.03 - 0.02 * Double(index % 3)
            let falling = max(0, age - 0.28 - 0.03 * Double(index % 4))
            guard age > 0, falling < 0.36 else { continue }
            var rock = context
            rock.opacity = 1 - pow(falling / 0.36, 2)
            rock.translateBy(x: fill.minX + min(fill.width * stone.x, fill.width + 24),
                             y: fill.midY + stone.y + 130 * CGFloat(falling * falling))
            rock.rotate(by: .degrees(Double(index * 47) + falling * 160))
            let scale = CGFloat(min(age / 0.07, 1)) * (1 - 0.4 * CGFloat(falling / 0.36))
            rock.scaleBy(x: scale, y: scale)
            rock.fill(Path(roundedRect: CGRect(x: -stone.size / 2, y: -stone.size * 0.42, width: stone.size, height: stone.size * 0.84),
                           cornerRadius: stone.size * 0.36), with: .color(Color(red: 0.47, green: 0.53, blue: 0.56)))
        }
    }
}
