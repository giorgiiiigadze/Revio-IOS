import SwiftUI

struct CarouselSkeletonPulse<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ViewBuilder let content: () -> Content

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
            let phase = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.6) / 1.6

            content()
                .opacity(reduceMotion ? 1 : 0.85 + 0.15 * cos(phase * 2 * .pi))
        }
    }
}

struct CarouselSkeletonCard: View {
    let cornerRadius: CGFloat
    var depth: CGFloat = 0

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        let face = Color(white: colorScheme == .dark ? 28.0 / 255 : 0.96)
        let detail = Color(white: colorScheme == .dark ? 48.0 / 255 : 0.88)

        shape
            .fill(face)
            .overlay { shape.strokeBorder(detail, lineWidth: 2) }
            .background {
                shape
                    .fill(detail)
                    .offset(y: depth)
            }
            .padding(.bottom, depth)
    }
}
