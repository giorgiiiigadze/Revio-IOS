import SwiftUI

struct SectionProgressRing: View {
    let completed: Int
    let total: Int
    let color: Color

    private let size: CGFloat = 36
    private let lineWidth: CGFloat = 4

    var body: some View {
        let progress = total > 0 ? Double(completed) / Double(total) : 0

        ZStack {
            Circle()
                .strokeBorder(color.opacity(0.25), lineWidth: lineWidth)

            Circle()
                .inset(by: lineWidth / 2)
                .trim(from: 0, to: progress)
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .opacity(progress > 0 ? 1 : 0)

            Text("\(completed)/\(total)")
                .font(.system(size: 11, weight: .bold).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.horizontal, 6)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(completed) of \(total) concepts completed")
    }
}

#if DEBUG
#Preview("Section Progress Ring") {
    HStack(spacing: 20) {
        SectionProgressRing(completed: 0, total: 8, color: RevioBadgePalette.blue.base)
        SectionProgressRing(completed: 3, total: 8, color: RevioBadgePalette.purple.base)
        SectionProgressRing(completed: 24, total: 24, color: RevioBadgePalette.coral.base)
    }
    .padding(24)
    .background(RevioDesign.Colors.tabPageBackground)
    .preferredColorScheme(.dark)
}
#endif
