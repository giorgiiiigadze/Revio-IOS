import SwiftUI
import UIKit
import CoreText

struct StreakView: View {
    var streakDays = 0
    var hasPracticedToday = false

    @Environment(\.colorScheme) private var colorScheme
    @State private var selectedMonth = Calendar.current.dateInterval(of: .month, for: .now)?.start ?? .now

    var body: some View {
        VStack(spacing: 0) {
            streakSummary
                .fixedSize(horizontal: false, vertical: true)
            monthlyOverview
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(pageBackground.ignoresSafeArea())
        .navigationTitle("Streak")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(RevioDesign.Colors.tabPageBackground, for: .navigationBar)
        .toolbarBackgroundVisibility(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
    }

    private var streakSummary: some View {
        VStack(spacing: 0) {
            StreakContainer(days: streakDays, isActive: hasPracticedToday)

            borderedContainer(height: 80)
                .overlay {
                    Text("Streak tracking is coming soon.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, RevioDesign.Spacing.medium)
                }
                .padding(20)
        }
        .background(RevioDesign.Colors.tabPageBackground)
    }

    private var monthlyOverview: some View {
        VStack(spacing: 12) {
            monthHeader

            HStack(spacing: 8) {
                borderedContainer(height: 72)
                borderedContainer(height: 72)
            }

            borderedContainer()
                .frame(maxHeight: .infinity)
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .padding(.bottom, 12)
    }

    private var monthHeader: some View {
        HStack(spacing: 0) {
            Text(selectedMonth, format: .dateTime.month(.wide).year())
                .font(.custom("Sansation-Bold", size: 18, relativeTo: .headline))
                .accessibilityAddTraits(.isHeader)

            Spacer()

            Button {
                moveMonth(by: -1)
            } label: {
                Image(systemName: "chevron.backward")
                    .font(.system(size: 17, weight: .semibold))
            }
            .accessibilityLabel("Previous month")

            Button {
                moveMonth(by: 1)
            } label: {
                Image(systemName: "chevron.forward")
                    .font(.system(size: 17, weight: .semibold))
            }
            .accessibilityLabel("Next month")
        }
        .buttonStyle(RevioPlainButtonStyle())
    }

    private func moveMonth(by offset: Int) {
        if let month = Calendar.current.date(byAdding: .month, value: offset, to: selectedMonth) {
            selectedMonth = month
        }
    }

    private func borderedContainer(height: CGFloat? = nil) -> some View {
        RoundedRectangle(cornerRadius: 16)
            .strokeBorder(RevioDesign.Colors.border, lineWidth: 2)
            .frame(height: height)
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }

    private var pageBackground: Color {
        Color(white: colorScheme == .dark ? 50.0 / 255.0 : 0.94)
    }
}

struct StreakContainer: View {
    let days: Int
    let isActive: Bool
    private let flameHeight: CGFloat = 154

    var body: some View {
        HStack(spacing: RevioDesign.Spacing.medium) {
            VStack(alignment: .leading, spacing: 0) {
                StreakNumber(value: days.formatted(), isActive: isActive)

                Spacer(minLength: 0)
                    .layoutPriority(-1)

                Text("Day streak!")
                    .font(RevioDesign.Typography.authAction)
                    .foregroundStyle(isActive ? Color.primary : Color.secondary)
            }
            .frame(height: flameHeight)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Practice streak")
            .accessibilityValue(days == 1 ? "1 day" : "\(days) days")

            Spacer(minLength: RevioDesign.Spacing.medium)

            Image("HomeFlame")
                .resizable()
                .scaledToFit()
                .frame(width: 104, height: flameHeight)
                .opacity(isActive ? 1 : 0.25)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 20)
//        .padding(.vertical, RevioDesign.Spacing.section)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity)
//        .background(Color.red)
    }
}

private struct StreakNumber: UIViewRepresentable {
    let value: String
    let isActive: Bool

    func makeUIView(context: Context) -> StreakNumberLabel {
        StreakNumberLabel()
    }

    func updateUIView(_ label: StreakNumberLabel, context: Context) {
        let fill = isActive ? UIColor(red: 1, green: 170.0 / 255, blue: 0, alpha: 1) : .secondaryLabel
        let stroke = isActive ? UIColor(red: 1, green: 225.0 / 255, blue: 148.0 / 255, alpha: 1) : .tertiaryLabel
        label.setNumber(value, fill: fill, stroke: stroke)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: StreakNumberLabel, context: Context) -> CGSize? {
        let size = uiView.intrinsicContentSize
        return CGSize(width: min(size.width, proposal.width ?? size.width),
                      height: min(size.height, proposal.height ?? size.height))
    }
}

private final class StreakNumberLabel: UIView {
    private let outlinePadding: CGFloat = 10
    private let font: UIFont = {
        let systemFont = UIFont.systemFont(ofSize: 92, weight: .heavy)
        let descriptor = systemFont.fontDescriptor.withDesign(.rounded) ?? systemFont.fontDescriptor
        return UIFont(descriptor: descriptor, size: systemFont.pointSize)
    }()

    private var value = ""
    private var fill = UIColor.secondaryLabel
    private var stroke = UIColor.tertiaryLabel

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
        contentMode = .redraw
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setNumber(_ value: String, fill: UIColor, stroke: UIColor) {
        self.value = value
        self.fill = fill
        self.stroke = stroke
        invalidateIntrinsicContentSize()
        setNeedsDisplay()
    }

    override var intrinsicContentSize: CGSize {
        let size = (value as NSString).size(withAttributes: [.font: font])
        return CGSize(width: ceil(size.width) + outlinePadding * 2,
                      height: ceil(size.height) + outlinePadding * 2)
    }

    override func draw(_ rect: CGRect) {
        let availableWidth = bounds.width - outlinePadding * 2
        let availableHeight = bounds.height - outlinePadding * 2
        guard let context = UIGraphicsGetCurrentContext(), availableWidth > 0, availableHeight > 0 else { return }

        let naturalSize = (value as NSString).size(withAttributes: [.font: font])
        let scale = min(1, availableWidth / max(naturalSize.width, 1), availableHeight / max(naturalSize.height, 1))
        let numberFont = font.withSize(font.pointSize * scale)
        let coreFont = numberFont as CTFont
        let fontKey = NSAttributedString.Key(kCTFontAttributeName as String)
        let colorKey = NSAttributedString.Key(kCTForegroundColorAttributeName as String)
        let strokeKey = NSAttributedString.Key(kCTStrokeColorAttributeName as String)
        let strokeWidthKey = NSAttributedString.Key(kCTStrokeWidthAttributeName as String)

        let outlinedLine = CTLineCreateWithAttributedString(NSAttributedString(string: value, attributes: [
            fontKey: coreFont,
            colorKey: stroke.resolvedColor(with: traitCollection).cgColor,
            strokeKey: stroke.resolvedColor(with: traitCollection).cgColor,
            strokeWidthKey: 18
        ]))
        let filledLine = CTLineCreateWithAttributedString(NSAttributedString(string: value, attributes: [
            fontKey: coreFont,
            colorKey: fill.resolvedColor(with: traitCollection).cgColor
        ]))

        // Give the stroke room inside the drawing surface, then draw the fill at the same baseline.
        let baseline = (bounds.height - numberFont.ascender - abs(numberFont.descender)) / 2 - numberFont.descender
        let position = CGPoint(x: outlinePadding, y: baseline)
        context.saveGState()
        context.translateBy(x: 0, y: bounds.height)
        context.scaleBy(x: 1, y: -1)
        context.textMatrix = .identity
        context.setLineJoin(.round)
        context.textPosition = position
        CTLineDraw(outlinedLine, context)
        context.textPosition = position
        CTLineDraw(filledLine, context)
        context.restoreGState()
    }
}

#Preview("Streak — Active") {
    NavigationStack {
        StreakView(streakDays: 7, hasPracticedToday: true)
    }
    .preferredColorScheme(.dark)
    .tint(.white)
}

#Preview("Streak — Inactive") {
    NavigationStack {
        StreakView()
    }
    .preferredColorScheme(.dark)
    .tint(.white)
}

#Preview("Streak — Light") {
    NavigationStack {
        StreakView(streakDays: 7, hasPracticedToday: true)
    }
    .preferredColorScheme(.light)
    .tint(.black)
}
