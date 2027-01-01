import SwiftUI

struct ComboStrike: Equatable {
    static let duration = 1.9

    /// The attempt that completed the combo.
    let id: UUID
    let count: Int
    let startedAt = Date.now
}

/// Lightning that shoots up into the progress bar.
struct ComboStrikeView: View {
    let strike: ComboStrike
    /// Where the lightning ends, in global coordinates.
    let target: CGPoint

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        GeometryReader { geometry in
            let origin = geometry.frame(in: .global).origin

            if !reduceMotion {
                TimelineView(.animation) { timeline in
                    ComboLightningFrame(
                        time: timeline.date.timeIntervalSince(strike.startedAt),
                        target: CGPoint(x: target.x - origin.x, y: target.y - origin.y)
                    )
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct ComboLightningFrame: View {
    let time: Double
    let target: CGPoint

    var body: some View {
        Canvas { context, size in
            drawLightning(in: context, size: size)
        }
    }

    // MARK: - Lightning

    /// From the progress bar down. `x` is a fraction of the page's width, `width` of the lightning's thickest part.
    private static let bends: [(x: CGFloat, y: CGFloat, width: CGFloat)] = [
        (0, 0, 1), (0.36, 0.1, 0.85), (0.49, 0.26, 0.5), (0.31, 0.42, 0.42),
        (0.32, 0.56, 0.5), (0.525, 0.84, 0.9), (0.505, 1, 1)
    ]

    private func drawLightning(in context: GraphicsContext, size: CGSize) {
        guard time > 0, time < 0.86, size.height > target.y else { return }
        // Shoots up in a tenth of a second, then leaves the way it came.
        let top = 1 - min(time / 0.1, 1)
        let bottom = 1 - pow(max(0, (time - 0.58) / 0.28), 1.6)
        guard bottom > top else { return }

        // Jumps between a few shapes at first, then stands still.
        let step = Int(time / 0.05)
        let shifts: [CGFloat] = [0.07, 0.07, 0.05, 0.02, -0.015, 0.01]
        let shift = step < shifts.count ? shifts[step] : 0
        let widths: [CGFloat] = [9, 10, 25, 22, 15, 24, 13, 14, 21, 12]
        let width = step < widths.count ? widths[step] : max(8, 12 - CGFloat(time - 0.5) * 12)

        let height = size.height - target.y
        let points = Self.bends.enumerated().map { index, bend in
            // Both ends keep their places.
            let x = index == 0 ? target.x : (bend.x + (index < Self.bends.count - 1 ? shift : 0)) * size.width
            return (center: CGPoint(x: x, y: target.y + bend.y * height), half: bend.width * width / 2)
        }
        var bolt = Path()
        bolt.addLines(points.map { CGPoint(x: $0.center.x - $0.half, y: $0.center.y) }
            + points.reversed().map { CGPoint(x: $0.center.x + $0.half, y: $0.center.y) })
        bolt.closeSubpath()

        var clipped = context
        clipped.clip(to: Path(CGRect(x: 0, y: target.y + top * height, width: size.width, height: (bottom - top) * height)))
        clipped.fill(bolt, with: .color(RevioDesign.Colors.comboLightning))
    }
}

/// The milestone announcement, displayed in the exercise below its answers.
struct ComboStrikeTitle: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let strike: ComboStrike

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let time = reduceMotion ? 1 : timeline.date.timeIntervalSince(strike.startedAt)
            Canvas { context, size in
                drawText(in: context, size: size, time: time)
            }
        }
        .frame(height: 76)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func drawText(in context: GraphicsContext, size: CGSize, time: Double) {
        let characters = Array("COMBO x\(strike.count)")
        let font = Font.system(size: 44, weight: .black, design: .rounded)
        let faces = characters.map { context.resolve(Text(String($0)).font(font).foregroundStyle(.white)) }
        let outlines = characters.map {
            context.resolve(Text(String($0)).font(font).foregroundStyle(RevioDesign.Colors.comboFill))
        }
        // Slightly closer than normal, so the outlines join into one shape.
        let widths = zip(characters, faces).map { character, face in
            character == " " ? 12 : face.measure(in: size).width - 0.5
        }
        let total = widths.reduce(0, +)
        // Narrow phones and long counts shrink it instead of cutting it off.
        let fit = min(1, (size.width - 48) / total)

        var letters: [GraphicsContext] = []
        var x = -total / 2
        for (index, width) in widths.enumerated() {
            let age = time - Double(index) * 0.014
            var letter = context
            letter.translateBy(x: size.width / 2, y: size.height / 2)
            letter.scaleBy(x: fit, y: fit)
            // The letters stand on a wave that settles.
            let wave = sin(Double(index) * 0.9 + 0.4)
            let swing = age > 0 ? 1 + 2.2 * exp(-age * 9) * cos(age * 22) : 0
            letter.translateBy(x: x + width / 2, y: -2.2 * wave * swing)
            letter.rotate(by: .degrees(2.4 * cos(Double(index) * 0.9 + 0.4) * swing))
            letter.concatenate(CGAffineTransform(a: 1, b: 0, c: -0.16, d: 1, tx: 0, ty: 0))
            let scale = Self.pop(age)
            letter.scaleBy(x: scale, y: scale)
            letters.append(letter)
            x += width
        }

        // Every outline goes below every face, so no letter covers its neighbour.
        for (letter, outline) in zip(letters, outlines) {
            for step in 0..<20 {
                let angle = Double(step) / 20 * 2 * .pi
                letter.draw(outline, at: CGPoint(x: cos(angle) * 5, y: sin(angle) * 5 + 1.5))
            }
        }
        for (letter, face) in zip(letters, faces) { letter.draw(face, at: .zero) }
    }

    /// Grows from nothing past full size and settles.
    private static func pop(_ age: Double) -> CGFloat {
        guard age > 0 else { return 0.001 }
        return max(0.001, 1 - exp(-age * 24) * cos(age * 26))
    }
}

/// Small lightning that crackles around the Continue button.
struct ComboButtonSparks: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date.now

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            ComboButtonSparksFrame(time: reduceMotion ? 1 : timeline.date.timeIntervalSince(start))
        }
        .frame(height: 84)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct ComboButtonSparksFrame: View {
    let time: Double

    var body: some View {
        Canvas { context, size in
            guard time > 0, time < 0.6 else { return }
            let step = Int(time / 0.06)
            let fade = 1 - time / 0.6
            for (index, x) in [0.09, 0.73, 0.92].enumerated() {
                // Each one goes out at its own moment.
                guard time < 0.6 - Double(index % 2) * 0.12 else { continue }
                let top = CGPoint(x: x * size.width, y: 14 + 8 * CGFloat(index % 2))
                var spark = Path()
                spark.move(to: top)
                for bend in 1...4 {
                    let side: CGFloat = bend.isMultiple(of: 2) ? -1 : 1
                    let reach = 4 + 7 * ComboNoise.value(index * 10 + bend, step)
                    spark.addLine(to: CGPoint(x: top.x + side * reach, y: top.y + CGFloat(bend) * 10))
                }
                context.stroke(spark, with: .color(RevioDesign.Colors.comboLightning),
                               style: StrokeStyle(lineWidth: 1 + 5 * fade, lineCap: .butt, lineJoin: .miter))
            }
        }
    }
}

/// Repeatable randomness, so that every moment always looks the same.
nonisolated enum ComboNoise {
    /// From 0 to 1.
    static func value(_ index: Int, _ step: Int) -> CGFloat {
        let wave = sin(Double(index) * 12.9898 + Double(step) * 78.233) * 43_758.5453
        return wave - wave.rounded(.down)
    }
}

#if DEBUG
#Preview("Combo x5") {
    ComboPreview().preferredColorScheme(.dark)
}

#Preview("Combo x5 — Light") {
    ComboPreview().preferredColorScheme(.light)
}

/// Every tap is one more correct answer.
private struct ComboPreview: View {
    @State private var combo = 3
    @State private var answered = 3
    @State private var attempt: UUID?
    @State private var strike: ComboStrike?
    @State private var bar = CGRect.zero

    var body: some View {
        let progress = Double(answered) / 10

        VStack(spacing: 40) {
            ExerciseProgressView(progress: progress, currentNumber: answered, totalCount: 10,
                                 combo: combo, correctAttempt: attempt)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { bar = $0 }
                .padding(.horizontal, 48)
                .padding(.top, 30)
            Text("Which gas do plants take in for photosynthesis?")
                .font(RevioDesign.Typography.exerciseQuestion)
            if let strike {
                ComboStrikeTitle(strike: strike)
                    .id(strike.id)
            }
            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity)
        .overlay {
            if let strike {
                ComboStrikeView(strike: strike, target: CGPoint(x: bar.minX + bar.width * progress, y: bar.midY))
                    .id(strike.id)
            }
        }
        .safeAreaInset(edge: .bottom) {
            HStack {
                Button("Correct") { answer(isCorrect: true) }
                Button("Wrong") { answer(isCorrect: false) }
            }
            .modifier(ExercisePrimaryActionStyle())
            .padding()
        }
        .background(RevioDesign.Colors.exerciseSessionBackground)
        .task(id: strike) {
            guard let current = strike else { return }
            try? await Task.sleep(for: .seconds(ComboStrike.duration))
            if strike == current { withAnimation { strike = nil } }
        }
    }

    private func answer(isCorrect: Bool) {
        answered = answered % 10 + 1
        combo = isCorrect ? combo + 1 : 0
        let id = UUID()
        attempt = isCorrect ? id : nil
        strike = Combo.isStrike(combo) ? ComboStrike(id: id, count: combo) : nil
    }
}
#endif
