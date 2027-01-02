import SwiftUI

/// A brain that fills with pink from the bottom and bounces when it is full.
struct BrainMeter: View {
    /// From 0, all gray, to 1, all pink.
    var fill: Double = 1
    let height: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let level = min(max(fill, 0), 1)
        // The stem takes up the bottom of the artwork, so the first point starts above it.
        let pinkHeight = level > 0 ? 0.32 + 0.68 * level : 0

        ZStack {
            artwork("BrainEmpty")
            artwork("Brain")
                .mask {
                    Rectangle()
                        .scaleEffect(y: pinkHeight, anchor: .bottom)
                }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.4), value: level)
        .keyframeAnimator(initialValue: 1.0, trigger: level >= 1) { [reduceMotion] content, scale in
            content.scaleEffect(reduceMotion || level < 1 ? 1 : scale)
        } keyframes: { _ in
            // Lets the pink reach the top first.
            LinearKeyframe(1, duration: 0.35)
            SpringKeyframe(1.18, duration: 0.2)
            SpringKeyframe(1, duration: 0.5, spring: .bouncy)
        }
        .accessibilityHidden(true)
    }

    private func artwork(_ name: String) -> some View {
        Image(name)
            .resizable()
            .scaledToFit()
            .frame(height: height)
    }
}

/// The level, with a brain that fills up on the way to the next one.
struct LevelCount: View {
    let level: XPLevel

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: RevioDesign.Spacing.small) {
            BrainMeter(fill: level.fraction, height: 28)

            Text("Lv \(level.number)")
                .font(.system(size: 17, weight: .bold).monospacedDigit())
                .foregroundStyle(RevioDesign.Colors.xpText)
                .contentTransition(.numericText(value: Double(level.number)))
                .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: level.number)
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Level \(level.number)")
        .accessibilityValue("\(level.xp_into_level) of \(level.level_cost) XP")
    }
}

/// The brain with an amount of XP beside it.
struct XPCount: View {
    let count: Int
    var fill: Double = 1
    var brainHeight: CGFloat = 28
    var font: Font = .system(size: 17, weight: .bold)
    var showsPlus = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: RevioDesign.Spacing.small) {
            BrainMeter(fill: fill, height: brainHeight)
                .keyframeAnimator(initialValue: 1.0, trigger: count) { [reduceMotion] content, scale in
                    content.scaleEffect(reduceMotion ? 1 : scale)
                } keyframes: { _ in
                    SpringKeyframe(1.25, duration: 0.15)
                    SpringKeyframe(1, duration: 0.4, spring: .bouncy)
                }

            Text(showsPlus ? "+\(count)" : count.formatted())
                .font(font.monospacedDigit())
                // Gray like the empty brain until the first point.
                .foregroundStyle(count == 0 ? Color(.systemGray2) : RevioDesign.Colors.xpText)
                .contentTransition(.numericText(value: Double(count)))
                .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: count)
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(count) XP")
    }
}

#if DEBUG
#Preview("Brain — Dark") {
    BrainPreview().preferredColorScheme(.dark)
}

#Preview("Brain — Light") {
    BrainPreview().preferredColorScheme(.light)
}

private struct BrainPreview: View {
    @State private var total = 4

    var body: some View {
        VStack(spacing: RevioDesign.Spacing.section) {
            BrainMeter(fill: XPLevel(total: total).fraction, height: 150)
            LevelCount(level: XPLevel(total: total))
            XPCount(count: total)
            Button("Earn XP") { total += 1 }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RevioDesign.Colors.tabPageBackground)
    }
}
#endif
