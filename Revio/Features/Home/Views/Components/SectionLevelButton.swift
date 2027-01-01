import SwiftUI

/// A raised disc that opens one level on the section page.
/// When selected, Rev hops out and rests about one face width above the disc,
/// so leave room there: Rev does not take up layout space.
struct SectionLevelButton: View {
    enum Status {
        case completed
        case available
        case upcoming

        var accessibilityValue: String {
            switch self {
            case .completed: "Completed"
            case .available: "Not completed"
            case .upcoming: "Not started"
            }
        }
    }

    let title: String
    let status: Status
    var palette: RevioBadgePalette = .blue
    /// Uses the review gradient in place of the palette.
    var isDue = false
    var isSelected = false
    var faceWidth: CGFloat = 80
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            if status == .completed {
                LevelCheckmark()
                    // White fades into the review gradient.
                    .fill(isDue ? .black : .white)
                    .frame(width: faceWidth * 0.22, height: faceWidth * 0.105)
            }
        }
        .buttonStyle(SectionLevelButtonStyle(
            colors: isDue ? .review : status == .upcoming && !isSelected ? .upcoming : .colored(palette),
            isSelected: isSelected,
            faceWidth: faceWidth
        ))
        .accessibilityLabel(title)
        .accessibilityValue(status.accessibilityValue)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Colors for each surface, from left to right; the disc's depth comes from their contrast.
private struct SectionLevelColors {
    let face: [Color]
    let segment: [Color]
    let front: [Color]
    let side: [Color]
    let halo: Color

    static let upcoming = Self(
        face: [Color(white: 0.62)],
        segment: [Color(white: 0.74)],
        front: [Color(white: 0.46)],
        side: [Color(white: 0.36)],
        halo: Color(white: 0.46)
    )

    static let review: Self = {
        let colors = RevioDesign.Colors.premiumReviewPalette
        return Self(
            face: colors.map { $0.mix(with: .white, by: 0.3) },
            segment: colors.map { $0.mix(with: .white, by: 0.65) },
            front: colors,
            side: colors.map { $0.mix(with: .black, by: 0.3) },
            halo: colors[1]
        )
    }()

    static func colored(_ palette: RevioBadgePalette) -> Self {
        Self(
            face: [palette.base.mix(with: .white, by: 0.4)],
            segment: [palette.base.mix(with: .white, by: 0.68)],
            front: [palette.base],
            side: [palette.base.mix(with: palette.dark, by: 0.4)],
            halo: palette.base
        )
    }

    static func fill(_ colors: [Color]) -> LinearGradient {
        LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing)
    }
}

private struct SectionLevelButtonStyle: ButtonStyle {
    let colors: SectionLevelColors
    let isSelected: Bool
    let faceWidth: CGFloat

    // Height of a circle seen from the disc's viewing angle, relative to its width.
    private let tilt: CGFloat = 0.59

    func makeBody(configuration: Configuration) -> some View {
        let depth = faceWidth * 0.078
        let press = configuration.isPressed ? depth * 0.7 : 0
        let baseWidth = faceWidth * 1.243
        let baseHeight = baseWidth * tilt
        let haloLine = faceWidth * 0.08
        // The same margin on every side keeps the halo's gap even around the disc.
        let haloMargin = haloLine + faceWidth * 0.06
        let haloSize = CGSize(width: baseWidth + haloMargin * 2, height: baseHeight + haloMargin * 2)

        ZStack {
            if isSelected {
                SectionLevelHalo(color: colors.halo, lineWidth: haloLine)
                    .transition(.opacity)
            }

            ZStack {
                Ellipse()
                    .fill(SectionLevelColors.fill(colors.side))
                DiscFrontFacet()
                    .fill(SectionLevelColors.fill(colors.front))
            }
            .frame(width: baseWidth, height: baseHeight)

            ZStack {
                Ellipse()
                    .fill(SectionLevelColors.fill(colors.face))
                SplitRing()
                    .fill(SectionLevelColors.fill(colors.segment))
                    .frame(width: faceWidth * 0.81, height: faceWidth * 0.81 * tilt)
                configuration.label
                SectionLevelSpotlight(isOn: isSelected, faceWidth: faceWidth, tilt: tilt)
            }
            .frame(width: faceWidth, height: faceWidth * tilt)
            .offset(y: press - depth)
        }
        // Reserve the halo's space so selecting a level never moves its neighbors.
        .frame(width: haloSize.width, height: haloSize.height)
        .contentShape(Ellipse())
        .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
        .animation(.easeOut(duration: 0.2), value: isSelected)
    }
}

/// The selected level's outline, with a white shine traveling around it.
private struct SectionLevelHalo: View {
    let color: Color
    let lineWidth: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Nobody sees the animation under a full-screen session, so it stops drawing there.
    @Environment(\.coversPracticeProgress) private var isCovered
    @Environment(\.colorScheme) private var colorScheme

    private let secondsPerLap = 2.4

    var body: some View {
        // Pure white would look like a gap in the ring on a white page.
        let shine = colorScheme == .dark ? Color.white : color.mix(with: .white, by: 0.65)

        GeometryReader { geometry in
            let size = geometry.size

            TimelineView(.animation(paused: reduceMotion || isCovered)) { context in
                let lap = context.date.timeIntervalSinceReferenceDate / secondsPerLap

                // Rotate the shine on a circle, then flatten it to follow the ellipse.
                Rectangle()
                    .fill(AngularGradient(
                        stops: [
                            .init(color: color, location: 0),
                            .init(color: shine, location: 0.14),
                            .init(color: shine, location: 0.2),
                            .init(color: color, location: 0.34),
                            .init(color: color, location: 1)
                        ],
                        center: .center
                    ))
                    .frame(width: size.width * 1.5, height: size.width * 1.5)
                    .rotationEffect(.degrees(reduceMotion ? 180 : lap.truncatingRemainder(dividingBy: 1) * 360))
                    .scaleEffect(y: size.height / size.width)
                    .position(x: size.width / 2, y: size.height / 2)
            }
            .mask {
                Ellipse()
                    .strokeBorder(lineWidth: lineWidth)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The lighter part of the disc's base that faces the viewer.
private struct DiscFrontFacet: Shape {
    func path(in rect: CGRect) -> Path {
        // The top edge stays hidden behind the face; only the slanted sides show.
        let top = rect.midY - rect.height * 0.1
        var wedge = Path()
        wedge.move(to: CGPoint(x: rect.midX - rect.width * 0.205, y: top))
        wedge.addLine(to: CGPoint(x: rect.midX + rect.width * 0.205, y: top))
        wedge.addLine(to: CGPoint(x: rect.midX + rect.width * 0.48, y: rect.maxY))
        wedge.addLine(to: CGPoint(x: rect.midX - rect.width * 0.48, y: rect.maxY))
        wedge.closeSubpath()

        return Path(ellipseIn: rect).intersection(wedge)
    }
}

/// An elliptical ring split into left and right halves by a straight gap.
private struct SplitRing: Shape {
    func path(in rect: CGRect) -> Path {
        let thickness: CGFloat = 0.118
        let gapWidth = rect.width * 0.067
        let hole = rect.insetBy(dx: rect.width * thickness, dy: rect.height * thickness)
        let gap = CGRect(x: rect.midX - gapWidth / 2, y: rect.minY, width: gapWidth, height: rect.height)

        return Path(ellipseIn: rect)
            .subtracting(Path(ellipseIn: hole))
            .subtracting(Path(gap))
    }
}

/// A sharp-cornered checkmark drawn flat on the tilted face.
private struct LevelCheckmark: Shape {
    func path(in rect: CGRect) -> Path {
        var line = Path()
        line.move(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.5))
        line.addLine(to: CGPoint(x: rect.minX + rect.width * 0.33, y: rect.maxY))
        line.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))

        return line.strokedPath(StrokeStyle(lineWidth: rect.width * 0.17, lineCap: .butt, lineJoin: .miter))
    }
}

#if DEBUG
#Preview("Section Level Button — Selected") {
    SectionLevelButton(
        title: "Neural Networks",
        status: .completed,
        isSelected: true,
        faceWidth: 220
    ) {}
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(RevioDesign.Colors.tabPageBackground)
    .preferredColorScheme(.dark)
}

#Preview("Section Level Button — States") {
    @Previewable @State var selection = 1
    let statuses: [SectionLevelButton.Status] = [.completed, .available, .upcoming]

    VStack(spacing: 80) {
        ForEach(statuses.indices, id: \.self) { index in
            SectionLevelButton(
                title: "Level \(index + 1)",
                status: statuses[index],
                isSelected: selection == index
            ) {
                selection = index
            }
        }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(RevioDesign.Colors.tabPageBackground)
    .preferredColorScheme(.dark)
}

#Preview("Section Level Button — Due") {
    VStack(spacing: 120) {
        SectionLevelButton(title: "Selected", status: .available, isDue: true, isSelected: true, faceWidth: 160) {}
        SectionLevelButton(title: "Completed", status: .completed, isDue: true, faceWidth: 160) {}
        SectionLevelButton(title: "Started", status: .available, isDue: true, faceWidth: 160) {}
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(RevioDesign.Colors.tabPageBackground)
    .preferredColorScheme(.dark)
}

#Preview("Section Level Button — Palettes") {
    VStack(spacing: 80) {
        ForEach(RevioBadgePalette.allCases, id: \.self) { palette in
            SectionLevelButton(
                title: palette.rawValue,
                status: .completed,
                palette: palette,
                isSelected: true
            ) {}
        }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(RevioDesign.Colors.tabPageBackground)
    .preferredColorScheme(.dark)
}
#endif
