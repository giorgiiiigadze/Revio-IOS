import SwiftUI

/// A small Rev whose petals light up as the section's concepts are finished.
struct SectionProgressRev: View {
    let completed: Int
    let total: Int
    let color: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let size: CGFloat = 30
    private static let petalCount = 8

    private var isComplete: Bool { total > 0 && completed >= total }

    /// The first concept always lights a petal, and the last petal waits for the last concept.
    private var litPetals: Int {
        guard total > 0, completed > 0 else { return 0 }
        return min(Self.petalCount, max(1, completed * Self.petalCount / total))
    }

    /// Asleep before the first concept, half awake on the way, wide awake at the end.
    private var eyeOpen: CGFloat {
        if isComplete { return 1 }
        return completed > 0 ? 0.55 : 0.2
    }

    var body: some View {
        HStack(spacing: 6) {
            rev
            Text("\(completed)/\(total)")
                .font(.system(size: 15, weight: .bold).monospacedDigit())
                .foregroundStyle(completed > 0 ? .primary : .secondary)
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(completed) of \(total) concepts completed")
    }

    private var rev: some View {
        // RevMascotBody's artwork is 647.65 units wide.
        let unit = size / 647.65

        return ZStack {
            petals
                .foregroundStyle(Color(.systemGray3))
            petals
                .foregroundStyle(color)
                .mask { PetalSweep(fraction: Double(litPetals) / Double(Self.petalCount)) }

            HStack(spacing: 66.73 * unit) {
                Capsule()
                Capsule()
            }
            .foregroundStyle(Color(red: 1, green: 252.0 / 255, blue: 244.0 / 255))
            .frame(width: 214.85 * unit, height: 147.79 * unit * eyeOpen)
            .offset(y: 46.32 * unit)
        }
        .frame(width: size, height: size)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.6), value: completed)
        .keyframeAnimator(initialValue: 1.0, trigger: isComplete) { [reduceMotion] content, scale in
            content.scaleEffect(reduceMotion ? 1 : scale)
        } keyframes: { _ in
            // Lets the last petal light up first.
            LinearKeyframe(1, duration: 0.5)
            SpringKeyframe(1.25, duration: 0.2)
            SpringKeyframe(1, duration: 0.5, spring: .bouncy)
        }
    }

    private var petals: some View {
        Image("RevMascotBody")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
    }
}

/// A clockwise wedge from the top. Rev's petals meet there and every 45° after,
/// so eighths of a turn always end between two petals.
private struct PetalSweep: Shape {
    var fraction: Double

    var animatableData: Double {
        get { fraction }
        set { fraction = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        var path = Path()
        guard fraction > 0 else { return path }
        path.move(to: center)
        path.addArc(center: center, radius: max(rect.width, rect.height),
                    startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * fraction), clockwise: false)
        path.closeSubpath()
        return path
    }
}

#if DEBUG
#Preview("Section Progress Rev") {
    @Previewable @State var completed = 0

    VStack(spacing: 24) {
        ForEach(0...5, id: \.self) { count in
            SectionProgressRev(completed: count, total: 5, color: RevioBadgePalette.blue.base)
        }
        SectionProgressRev(completed: 9, total: 24, color: RevioBadgePalette.purple.base)
        SectionProgressRev(completed: 24, total: 24, color: RevioBadgePalette.coral.base)

        Divider()

        SectionProgressRev(completed: completed, total: 5, color: RevioBadgePalette.blue.base)
        Button("Finish one") { completed = (completed + 1) % 6 }
    }
    .padding(24)
    .background(RevioDesign.Colors.tabPageBackground)
    .preferredColorScheme(.dark)
}
#endif
