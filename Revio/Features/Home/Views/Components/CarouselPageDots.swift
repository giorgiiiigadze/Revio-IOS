import SwiftUI

/// Dots showing which card is centered. With many cards only a few dots show at a time:
/// they slide along with the current one, and shrink toward a side that has more.
struct CarouselPageDots: View {
    let count: Int
    let current: Int
    var color: Color = RevioBadgePalette.blue.base

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let maxVisible = 7
    private let dotSize: CGFloat = 8
    private let spacing = RevioDesign.Spacing.small

    var body: some View {
        let visible = min(count, maxVisible)
        // Keeps the current dot in the middle, except near either end.
        let first = min(max(0, current - maxVisible / 2), count - visible)
        let step = dotSize + spacing
        // Dots just outside are kept so they can slide in; the rest would only slow down long lists.
        let nearby = max(0, first - maxVisible)..<min(count, first + visible + maxVisible)
        let middle = CGFloat(first) + CGFloat(visible - 1) / 2

        ZStack {
            ForEach(nearby, id: \.self) { index in
                Circle()
                    .fill(index == current ? AnyShapeStyle(color) : AnyShapeStyle(.primary.opacity(0.14)))
                    .frame(width: dotSize, height: dotSize)
                    .scaleEffect(scale(of: index, first: first, last: first + visible - 1))
                    .offset(x: (CGFloat(index) - middle) * step)
            }
        }
        .frame(width: CGFloat(visible) * step - spacing, height: dotSize)
        .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: current)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Concept \(current + 1) of \(count)")
    }

    private func scale(of index: Int, first: Int, last: Int) -> CGFloat {
        if index < first || index > last { return 0 }
        // Distance to the nearest side that still has hidden dots.
        let toStart = first > 0 ? index - first : .max
        let toEnd = last < count - 1 ? last - index : .max

        switch min(toStart, toEnd) {
        case 0: return 0.4
        case 1: return 0.7
        default: return 1
        }
    }
}

#if DEBUG
#Preview("Carousel Page Dots") {
    @Previewable @State var current = 0

    VStack(spacing: RevioDesign.Spacing.section) {
        CarouselPageDots(count: 5, current: min(current, 4))
        CarouselPageDots(count: 20, current: current)
        HStack {
            Button("Previous") { current = max(0, current - 1) }
            Button("Next") { current = min(19, current + 1) }
        }
        .buttonStyle(.bordered)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(RevioDesign.Colors.tabPageBackground)
    .preferredColorScheme(.dark)
}
#endif
