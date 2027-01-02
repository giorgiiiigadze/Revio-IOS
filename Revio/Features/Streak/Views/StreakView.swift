import SwiftUI
import UIKit
import CoreText

struct StreakView: View {
    @State private var model: StreakModel
    @State private var selectedMonth = Calendar.streak.dateInterval(of: .month, for: .now)?.start ?? .now
    @Environment(\.scenePhase) private var scenePhase

    init(auth: AuthService?) {
        _model = State(initialValue: StreakModel(auth: auth))
    }

    #if DEBUG
    fileprivate init(model: StreakModel) {
        _model = State(initialValue: model)
    }
    #endif

    var body: some View {
        GeometryReader { geometry in
            // Fills the page, and scrolls only where the calendar would get too small.
            ScrollView {
                VStack(spacing: 0) {
                    streakSummary
                        .fixedSize(horizontal: false, vertical: true)
                    monthlyOverview
                }
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            // The flame's droplets rise into the navigation bar, so nothing there may cover them.
            .scrollClipDisabled()
            .scrollEdgeEffectHidden(true, for: .top)
            .background {
                VStack(spacing: 0) {
                    RevioDesign.Colors.tabPageBackground
                        .frame(height: geometry.safeAreaInsets.top)
                    RevioDesign.Colors.streak
                }
                .ignoresSafeArea()
            }
        }
        .navigationTitle("Streak")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .task(id: selectedMonth) { await model.refresh(month: selectedMonth) }
        // The day may have changed while the app was away.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { reload() }
        }
    }

    private func reload() {
        Task { await model.refresh(month: selectedMonth) }
    }

    private var streakSummary: some View {
        VStack(spacing: 0) {
            StreakContainer(days: model.summary?.current_streak, isActive: model.summary?.studied_today == true)

            borderedContainer(minHeight: 80) {
                VStack(spacing: RevioDesign.Spacing.xSmall) {
                    if let summary = model.summary {
                        Text(status(summary))
                            .font(.body)
                        if let milestone = summary.next_milestone, summary.current_streak > 0 {
                            let remaining = milestone - summary.current_streak
                            Text("\(remaining) more \(remaining == 1 ? "day" : "days") to a \(milestone)-day streak")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    if model.summaryFailed {
                        Text(model.summary == nil ? "Couldn’t load your streak." : "Couldn’t refresh your streak.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Button("Try again", action: reload)
                            .font(.subheadline.bold())
                    }
                }
                .multilineTextAlignment(.center)
                .padding(RevioDesign.Spacing.medium)
            }
            .padding(RevioDesign.Spacing.page)
        }
        .background(RevioDesign.Colors.tabPageBackground)
    }

    private func status(_ summary: StreakSummary) -> LocalizedStringKey {
        if summary.studied_today { return "You studied today. Come back tomorrow to keep it going." }
        return summary.current_streak > 0
            ? "Finish a session before midnight to extend your streak."
            : "Finish a session to start a streak."
    }

    private var monthlyOverview: some View {
        VStack(spacing: RevioDesign.Spacing.medium) {
            monthHeader

            HStack(spacing: RevioDesign.Spacing.medium) {
                statistic("Longest streak", value: model.summary.map { $0.longest_streak == 1 ? "1 day" : "\($0.longest_streak) days" })
                statistic("Streak freezes", value: model.summary.map { "\($0.freezes_available) of \($0.max_freezes)" })
            }

            borderedContainer(border: .white) {
                let kinds = model.kinds(in: selectedMonth)
                if kinds == nil, model.monthFailed {
                    VStack(spacing: RevioDesign.Spacing.small) {
                        Text("Couldn’t load this month.")
                        Button("Try again", action: reload)
                            .bold()
                    }
                } else {
                    StreakMonthGrid(month: selectedMonth, kinds: kinds ?? [:])
                        .padding(RevioDesign.Spacing.medium)
                }
            }
            .frame(minHeight: 240, maxHeight: .infinity)
        }
        .padding(.horizontal, RevioDesign.Spacing.page)
        .padding(.top, RevioDesign.Spacing.xSmall)
        .padding(.bottom, RevioDesign.Spacing.medium)
        .foregroundStyle(.white)
    }

    private func statistic(_ title: LocalizedStringKey, value: String?) -> some View {
        borderedContainer(minHeight: 72, border: .white) {
            VStack(spacing: RevioDesign.Spacing.xSmall) {
                // Holds its place while the summary loads.
                Text(value ?? " ")
                    .font(.custom("Sansation-Bold", size: 20, relativeTo: .title3))
                Text(title)
                    .font(.subheadline)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(RevioDesign.Spacing.small)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    private var monthHeader: some View {
        HStack(spacing: 0) {
            Text(selectedMonth, format: .dateTime.month(.wide).year())
                .rollingText(value: selectedMonth)
                .font(.custom("Sansation-Bold", size: 18, relativeTo: .headline))
                .accessibilityAddTraits(.isHeader)

            Spacer()

            Button {
                moveMonth(by: -1)
            } label: {
                Image(systemName: "chevron.backward")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .accessibilityLabel("Previous month")

            Button {
                moveMonth(by: 1)
            } label: {
                Image(systemName: "chevron.forward")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .accessibilityLabel("Next month")
            .disabled(isCurrentMonth)
            .opacity(isCurrentMonth ? 0.4 : 1)
        }
        .buttonStyle(RevioPlainButtonStyle())
    }

    private func moveMonth(by offset: Int) {
        if let month = Calendar.streak.date(byAdding: .month, value: offset, to: selectedMonth) {
            selectedMonth = month
        }
    }

    private var isCurrentMonth: Bool {
        Calendar.streak.isDate(selectedMonth, equalTo: .now, toGranularity: .month)
    }

    private func borderedContainer(minHeight: CGFloat? = nil, border: Color = RevioDesign.Colors.border,
                                   @ViewBuilder content: () -> some View) -> some View {
        content()
            .frame(maxWidth: .infinity, minHeight: minHeight, maxHeight: .infinity)
            .overlay {
                RoundedRectangle(cornerRadius: RevioDesign.Radius.large)
                    .strokeBorder(border, lineWidth: 1)
                    .allowsHitTesting(false)
            }
    }
}

struct StreakContainer: View {
    /// Nil until the streak loads.
    let days: Int?
    let isActive: Bool
    private let flameHeight: CGFloat = 154

    var body: some View {
        HStack(spacing: RevioDesign.Spacing.medium) {
            // The number and its label together are as tall as the flame.
            VStack(spacing: RevioDesign.Spacing.medium) {
                StreakNumber(value: (days ?? 0).formatted(), isActive: isActive)
                    .opacity(days == nil ? 0 : 1)
                    // A 7 or a 1 stands to one side of its own width, so the label centers under its foot.
                    .alignmentGuide(HorizontalAlignment.center) { number in
                        number.width * StreakNumberLabel.footCenter(of: (days ?? 0).formatted())
                    }

                Text("Day streak!")
                    .font(RevioDesign.Typography.authAction)
                    .foregroundStyle(isActive ? Color.primary : Color.secondary)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Practice streak")
            .accessibilityValue(days.map { $0 == 1 ? "1 day" : "\($0) days" } ?? "Not loaded")

            Spacer(minLength: RevioDesign.Spacing.medium)

            IdleFlame(isLit: isActive, height: flameHeight)
        }
        .padding(.horizontal, RevioDesign.Spacing.page)
        .padding(.top, RevioDesign.Spacing.small)
        .frame(maxWidth: .infinity)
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
        // Shrinks both ways together, so a long number leaves no empty space around it.
        let size = uiView.intrinsicContentSize
        let scale = min(1, (proposal.width ?? size.width) / size.width)
        return CGSize(width: size.width * scale, height: size.height * scale)
    }
}

private final class StreakNumberLabel: UIView {
    /// Percent of the font size. Half of it falls outside the digits.
    private static let strokePercent: CGFloat = 18
    private static let font: UIFont = {
        let systemFont = UIFont.systemFont(ofSize: 128, weight: .heavy)
        let descriptor = systemFont.fontDescriptor.withDesign(.rounded) ?? systemFont.fontDescriptor
        return UIFont(descriptor: descriptor, size: systemFont.pointSize)
    }()

    private let strokePercent = StreakNumberLabel.strokePercent
    private let font = StreakNumberLabel.font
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

    /// Where the middle of the number's base falls, as a fraction of the view's width.
    static func footCenter(of value: String) -> CGFloat {
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: value, attributes: [.font: font]))
        let path = CGMutablePath()
        for run in CTLineGetGlyphRuns(line) as? [CTRun] ?? [] {
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(), &glyphs)
            CTRunGetPositions(run, CFRange(), &positions)
            for (glyph, position) in zip(glyphs, positions) {
                guard let shape = CTFontCreatePathForGlyph(font as CTFont, glyph, nil) else { continue }
                path.addPath(shape, transform: CGAffineTransform(translationX: position.x, y: position.y))
            }
        }

        let digits = path.boundingBoxOfPath
        guard !digits.isNull, digits.width > 0 else { return 0.5 }
        // Core Text's y axis points up, so the base starts at minY.
        let base = CGRect(x: digits.minX, y: digits.minY, width: digits.width, height: digits.height / 4)
        let foot = path.intersection(CGPath(rect: base, transform: nil)).boundingBoxOfPath
        guard !foot.isNull else { return 0.5 }
        let outline = font.pointSize * strokePercent / 200
        return (foot.midX - digits.minX + outline) / (digits.width + outline * 2)
    }

    /// The visible digits without the font's own spacing, so the number lines up with what is around it.
    private func digitBounds(_ font: UIFont) -> CGRect {
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: value, attributes: [.font: font]))
        return CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
    }

    private func outline(_ font: UIFont) -> CGFloat { font.pointSize * strokePercent / 200 }

    override var intrinsicContentSize: CGSize {
        let digits = digitBounds(font), outline = outline(font)
        return CGSize(width: max(1, ceil(digits.width + outline * 2)),
                      height: max(1, ceil(digits.height + outline * 2)))
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext(), bounds.width > 0, bounds.height > 0 else { return }

        let naturalSize = intrinsicContentSize
        let scale = min(1, bounds.width / naturalSize.width, bounds.height / naturalSize.height)
        let numberFont = font.withSize(font.pointSize * scale)
        let digits = digitBounds(numberFont)
        let coreFont = numberFont as CTFont
        let fontKey = NSAttributedString.Key(kCTFontAttributeName as String)
        let colorKey = NSAttributedString.Key(kCTForegroundColorAttributeName as String)
        let strokeKey = NSAttributedString.Key(kCTStrokeColorAttributeName as String)
        let strokeWidthKey = NSAttributedString.Key(kCTStrokeWidthAttributeName as String)

        let outlinedLine = CTLineCreateWithAttributedString(NSAttributedString(string: value, attributes: [
            fontKey: coreFont,
            colorKey: stroke.resolvedColor(with: traitCollection).cgColor,
            strokeKey: stroke.resolvedColor(with: traitCollection).cgColor,
            strokeWidthKey: strokePercent
        ]))
        let filledLine = CTLineCreateWithAttributedString(NSAttributedString(string: value, attributes: [
            fontKey: coreFont,
            colorKey: fill.resolvedColor(with: traitCollection).cgColor
        ]))

        // Give the stroke room inside the drawing surface, then draw the fill at the same baseline.
        let position = CGPoint(x: outline(numberFont) - digits.minX, y: (bounds.height - digits.height) / 2 - digits.minY)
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

#if DEBUG
#Preview("Streak — Active") {
    NavigationStack { StreakView(model: streakPreviewModel(studiedToday: true)) }
        .preferredColorScheme(.dark)
        .tint(.white)
}

#Preview("Streak — Inactive") {
    NavigationStack { StreakView(model: streakPreviewModel(studiedToday: false)) }
        .preferredColorScheme(.dark)
        .tint(.white)
}

#Preview("Streak — Light") {
    NavigationStack { StreakView(model: streakPreviewModel(studiedToday: true)) }
        .preferredColorScheme(.light)
        .tint(.black)
}

/// The last eight days, one of them frozen.
@MainActor private func streakPreviewModel(studiedToday: Bool) -> StreakModel {
    var kinds: [String: StreakDay.Kind] = [:]
    for offset in (studiedToday ? 0 : 1)...7 {
        guard let date = Calendar.streak.date(byAdding: .day, value: -offset, to: .now) else { continue }
        kinds[RecallService.day(date)] = offset == 3 ? .frozen : .studied
    }
    let count = kinds.values.count { $0 == .studied }
    return StreakModel(
        summary: StreakSummary(current_streak: count, longest_streak: 12, studied_today: studiedToday,
                               freezes_available: 1, max_freezes: 2, next_milestone: count < 7 ? 7 : 30),
        month: .now, kinds: kinds
    )
}
#endif
