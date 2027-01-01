import SwiftUI

/// Empty cards with an item on top, filled with the descriptions that wait below them.
/// A description is dragged onto a card, or tapped to go to the first empty one.
struct MatchingExerciseView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let cornerRadius = ExerciseAnswerBox.cornerRadius
    private static let cardSpacing = RevioDesign.Spacing.medium
    private static let space = NamedCoordinateSpace.named("matching")
    /// Seconds between one right card's jump and the next, as for select-all.
    private static let stagger = 0.08

    let left: [ExerciseOption]
    let right: [ExerciseOption]
    /// The description's ID on each card from top to bottom, empty until the card is filled.
    @Binding var answer: [String]
    /// Nil until the answer is graded.
    var correctOrder: [String]? = nil
    /// Leaves the rest of each description free for scrolling when the page is taller than the screen.
    var dragsByHandleOnly = false

    @State private var held: HeldDescription?
    /// Also resets when the system interrupts the drag, which never reports an end.
    @GestureState private var isTouching = false

    private struct HeldDescription {
        let id: String
        var translation = CGSize.zero
        /// The card under the finger.
        var target: Int?
    }

    var body: some View {
        VStack(spacing: RevioDesign.Spacing.large) {
            VStack(spacing: Self.cardSpacing) {
                ForEach(Array(left.enumerated()), id: \.element.id) { index, item in
                    card(item, at: index)
                        // A right card jumps in front of the one above it.
                        .zIndex(isRight(at: index) == true ? Double(index + 1) : 0)
                }
            }
            tray
        }
        // All descriptions are drawn on top and only move between their places on the cards and in the tray.
        .overlayPreferenceValue(PlaceAnchors.self) { anchors in
            // Graded cards hold their description themselves, so that it jumps along with them.
            if correctOrder == nil {
                GeometryReader { geometry in
                    descriptions(places: anchors.mapValues { geometry[$0] })
                }
            }
        }
        .coordinateSpace(Self.space)
        .onChange(of: isTouching) { _, isTouching in
            if !isTouching { held = nil }
        }
        .onChange(of: isEnabled) { _, isEnabled in
            if !isEnabled { held = nil }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: held?.id) { _, id in id != nil }
        .sensoryFeedback(.selection, trigger: held?.target) { _, target in target != nil }
    }

    // MARK: Cards

    private func card(_ item: ExerciseOption, at index: Int) -> some View {
        let isRight = isRight(at: index)
        let color = isRight.map { $0 ? RevioDesign.Colors.correctAnswer : RevioDesign.Colors.incorrectAnswerBorder }
        let isTarget = held?.target == index
        let isDark = colorScheme == .dark
        // The same outline as the ordering tiles.
        let border = color ?? (isTarget ? RevioDesign.Colors.correctAnswer : ExerciseAnswerBox.neutralBorder(for: colorScheme))
        let face = Color(white: isDark ? 0.135 : 1)
        let header = Color(white: isDark ? 0.18 : 0.95)
        let shape = RoundedRectangle(cornerRadius: Self.cornerRadius)
        let description = right.first { answer.indices.contains(index) && $0.id == answer[index] }
        // Only the right cards wait for each other, from top to bottom.
        let turn = isRight == true ? (0..<index).count { self.isRight(at: $0) == true } : 0

        return VStack(spacing: 0) {
            Text(item.text)
                .font(RevioDesign.Typography.answerTitle)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(color.map { header.mix(with: $0, by: 0.22) } ?? header)
            ZStack {
                // Every card is as tall as the longest description needs, so nothing moves when it is filled.
                ForEach(right) { descriptionRow($0.text).hidden() }
                if correctOrder != nil {
                    descriptionRow(description?.text ?? "", isRight: isRight, markColor: color)
                }
            }
            .background {
                if correctOrder == nil, description == nil || description?.id == held?.id {
                    emptyPlace(cornerRadius: 10).padding(6)
                }
            }
            .anchorPreference(key: PlaceAnchors.self, value: .bounds) { [.slot(index): $0] }
        }
        .background(color.map { face.mix(with: $0, by: 0.1) } ?? face)
        .clipShape(shape)
        .overlay { shape.strokeBorder(border, lineWidth: 2) }
        .animation(.easeOut(duration: 0.12), value: isTarget)
        .transformAnchorPreference(key: PlaceAnchors.self, value: .bounds) { $0[.card(index)] = $1 }
        .modifier(AnswerReaction(isCorrect: isRight, style: .choice, delay: Double(turn) * Self.stagger,
                                 cornerRadius: Self.cornerRadius))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.text)
        .accessibilityValue(accessibilityValue(description?.text, isRight: isRight))
    }

    private func emptyPlace(cornerRadius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: cornerRadius)
            .fill(Color(white: colorScheme == .dark ? 0.19 : 0.92))
    }

    private func descriptionRow(_ text: String, isRight: Bool? = nil, markColor: Color? = nil,
                                isHeld: Bool = false) -> some View {
        HStack(spacing: 10) {
            Text(text)
                .font(RevioDesign.Typography.answer)
                .frame(maxWidth: .infinity, alignment: .leading)
            TileMark(isRight: isRight, color: markColor ?? (isHeld ? .primary : Color(white: 0.5)))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .frame(minHeight: RevioDesign.Size.controlMinHeight)
    }

    // MARK: Descriptions

    /// The places the descriptions start in. They stay when a description leaves, so the others never move.
    private var tray: some View {
        FlowLayout(spacing: 10, rowSpacing: 10) {
            ForEach(right) { option in
                descriptionRow(option.text)
                    .hidden()
                    // Keeps rounding from wrapping the text.
                    .padding(.horizontal, 0.5)
                    .background { emptyPlace(cornerRadius: Self.cornerRadius) }
                    .anchorPreference(key: PlaceAnchors.self, value: .bounds) { [.tray(option.id): $0] }
            }
        }
        .frame(maxWidth: .infinity)
        // Every description is on a card by then.
        .opacity(correctOrder == nil ? 1 : 0)
        .accessibilityHidden(true)
    }

    private func descriptions(places: [Place: CGRect]) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(right) { option in
                let card = answer.firstIndex(of: option.id)
                if let home = places[card.map { .slot($0) } ?? .tray(option.id)] {
                    let isHeld = held?.id == option.id
                    let translation = isHeld ? held?.translation ?? .zero : .zero
                    description(option, card: card, isHeld: isHeld, places: places)
                        .frame(width: home.width, height: home.height)
                        .offset(x: home.minX + translation.width, y: home.minY + translation.height)
                        // The held description stays right under the finger. Every other move is animated.
                        .animation(isHeld ? nil : moveAnimation, value: card)
                        .animation(isHeld ? nil : moveAnimation, value: isHeld)
                        .zIndex(isHeld ? 1 : 0)
                }
            }
        }
    }

    private func description(_ option: ExerciseOption, card: Int?, isHeld: Bool, places: [Place: CGRect]) -> some View {
        let isDark = colorScheme == .dark
        let shape = RoundedRectangle(cornerRadius: Self.cornerRadius)

        return descriptionRow(option.text, isHeld: isHeld)
            .frame(maxHeight: .infinity)
            .background {
                // On a card, the card's own outline is enough.
                shape.fill(RevioDesign.Colors.exerciseSessionBackground)
                    .strokeBorder(ExerciseAnswerBox.neutralBorder(for: colorScheme), lineWidth: 2)
                    .opacity(card == nil && !isHeld ? 1 : 0)
                shape.fill(Color(white: isDark ? 0.23 : 1))
                    .strokeBorder(.primary, lineWidth: 2)
                    .shadow(color: .black.opacity(isDark ? 0.5 : 0.18), radius: 10, y: 5)
                    .opacity(isHeld ? 1 : 0)
            }
            .rotationEffect(.degrees(isHeld && !reduceMotion ? -1.5 : 0))
            .animation(reduceMotion ? nil : .spring(duration: 0.25, bounce: 0.3), value: isHeld)
            .contentShape(.rect)
            .onTapGesture { tap(option.id) }
            .overlay(alignment: .trailing) {
                Color.clear
                    .frame(maxWidth: dragsByHandleOnly ? 52 : .infinity, maxHeight: .infinity)
                    .contentShape(.rect)
                    .gesture(drag(option.id, places: places), isEnabled: isEnabled)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(option.text)
            .accessibilityValue(card.map { Text("Under \(left[$0].text)") } ?? Text("Not placed"))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { tap(option.id) }
            .accessibilityActions {
                ForEach(Array(left.enumerated()), id: \.element.id) { index, item in
                    if index != card {
                        Button("Place under \(item.text)") { place(option.id, on: index) }
                    }
                }
            }
    }

    private func drag(_ id: String, places: [Place: CGRect]) -> some Gesture {
        // The coordinates of the whole exercise, because the description itself moves along with the finger.
        DragGesture(minimumDistance: 0, coordinateSpace: Self.space)
            .updating($isTouching) { _, isTouching, _ in isTouching = true }
            .onChanged { value in
                if held == nil { held = HeldDescription(id: id) }
                // A second finger cannot take another description.
                guard held?.id == id else { return }
                held?.translation = value.translation
                held?.target = isTap(value) ? nil : card(at: value.location, places: places)
            }
            .onEnded { value in
                guard held?.id == id else { return }
                held = nil
                if isTap(value) { tap(id) } else { place(id, on: card(at: value.location, places: places)) }
            }
    }

    private func isTap(_ value: DragGesture.Value) -> Bool {
        hypot(value.translation.width, value.translation.height) < 8
    }

    private func card(at point: CGPoint, places: [Place: CGRect]) -> Int? {
        left.indices.first { index in
            // The gaps between the cards belong to the nearest one.
            places[.card(index)]?.insetBy(dx: -RevioDesign.Spacing.large, dy: -Self.cardSpacing / 2).contains(point) == true
        }
    }

    /// Goes to the first empty card, or back down from its card.
    private func tap(_ id: String) {
        if answer.contains(id) {
            place(id, on: nil)
        } else if let empty = answer.firstIndex(of: "") {
            place(id, on: empty)
        }
    }

    private func place(_ id: String, on card: Int?) {
        guard isEnabled else { return }
        answer = MatchingAnswer.placing(id, on: card, in: answer)
    }

    private var moveAnimation: Animation? { reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.15) }

    // MARK: Result

    /// Nil until the answer is graded.
    private func isRight(at index: Int) -> Bool? {
        guard let correctOrder, correctOrder.indices.contains(index), answer.indices.contains(index) else { return nil }
        return correctOrder[index] == answer[index]
    }

    private func accessibilityValue(_ description: String?, isRight: Bool?) -> Text {
        guard let description else { return Text("Empty") }
        switch isRight {
        case nil: return Text(description)
        case true?: return Text("\(description), correct")
        case false?: return Text("\(description), incorrect")
        }
    }
}

private enum Place: Hashable {
    /// The whole card, and the part of it that holds the description.
    case card(Int), slot(Int)
    case tray(String)
}

private struct PlaceAnchors: PreferenceKey {
    static let defaultValue: [Place: Anchor<CGRect>] = [:]
    static func reduce(value: inout [Place: Anchor<CGRect>], nextValue: () -> [Place: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

#if DEBUG
#Preview("Matching — Dark") { MatchingPreview().preferredColorScheme(.dark) }
#Preview("Matching — Light") { MatchingPreview().preferredColorScheme(.light) }

/// Fill every card, then tap the button to grade them.
private struct MatchingPreview: View {
    @State private var answer = ["1", "", "", ""]
    @State private var isGraded = false

    var body: some View {
        VStack(alignment: .leading, spacing: RevioDesign.Spacing.section) {
            ExerciseQuestionText(question: "Drag each description under its concept.")
            MatchingExerciseView(
                left: [ExerciseOption(id: "a", text: "Gini impurity"), ExerciseOption(id: "b", text: "Quality of a split"),
                       ExerciseOption(id: "c", text: "Incorrect labeling probability"),
                       ExerciseOption(id: "d", text: "Subset distribution")],
                right: [ExerciseOption(id: "1", text: "How mixed a node is"),
                        ExerciseOption(id: "2", text: "Chance of a wrong label"),
                        ExerciseOption(id: "3", text: "How well groups are separated"),
                        ExerciseOption(id: "4", text: "Share of each class in a group")],
                answer: $answer,
                correctOrder: isGraded ? ["1", "3", "2", "4"] : nil
            )
            .disabled(isGraded)
            Spacer()
            Button(isGraded ? "Try again" : "Check") { isGraded.toggle() }
                .modifier(ExercisePrimaryActionStyle())
                .disabled(answer.contains(""))
        }
        .padding()
        .background(RevioDesign.Colors.exerciseSessionBackground.ignoresSafeArea())
    }
}
#endif
