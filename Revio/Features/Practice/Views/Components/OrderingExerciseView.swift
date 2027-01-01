import SwiftUI

/// Numbered tiles that are dragged into the right order.
struct OrderingExerciseView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let spacing: CGFloat = 8
    /// Seconds between one right tile's jump and the next, as for select-all.
    private static let stagger = 0.08

    let items: [ExerciseOption]
    /// The item IDs from top to bottom.
    @Binding var answer: [String]
    /// Nil until the answer is graded.
    var correctOrder: [String]? = nil
    /// Leaves the rest of each tile free for scrolling when the page is taller than the screen.
    var dragsByHandleOnly = false

    @State private var heights: [String: CGFloat] = [:]
    @State private var held: HeldTile?
    /// Also resets when the system interrupts the drag, which never reports an end.
    @GestureState private var isTouching = false

    private struct HeldTile: Equatable {
        let id: String
        /// The tile's top edge when the finger has not moved.
        let start: CGFloat
        var translation: CGFloat = 0
        var top: CGFloat { start + translation }
    }

    var body: some View {
        // The tiles are always laid out in their first order and only offset from there, so that moving
        // the others never shifts the tile under the finger.
        VStack(spacing: Self.spacing) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                let position = answer.firstIndex(of: item.id) ?? index
                let isHeld = held?.id == item.id

                tile(item, position: position, isHeld: isHeld)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heights[item.id] = $0 }
                    .offset(y: top(of: item.id, at: position) - layoutTop(at: index))
                    // The held tile stays right under the finger. The others make room for it.
                    .animation(isHeld ? nil : moveAnimation, value: position)
                    .animation(isHeld ? nil : moveAnimation, value: isHeld)
                    .zIndex(zIndex(at: position, isHeld: isHeld))
                    .accessibilitySortPriority(Double(-position))
            }
        }
        .accessibilityElement(children: .contain)
        .onChange(of: isTouching) { _, isTouching in
            if !isTouching { held = nil }
        }
        .onChange(of: isEnabled) { _, isEnabled in
            if !isEnabled { held = nil }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: held?.id) { _, id in id != nil }
        .sensoryFeedback(.selection, trigger: answer) { _, _ in held != nil }
    }

    private func tile(_ item: ExerciseOption, position: Int, isHeld: Bool) -> some View {
        let isRight = isRight(at: position)
        let color = isRight.map { $0 ? RevioDesign.Colors.correctAnswer : RevioDesign.Colors.incorrectAnswerBorder }
        let fill = isRight.map { $0 ? RevioDesign.Colors.correctAnswer : RevioDesign.Colors.incorrectAnswerFill }
        let background = RevioDesign.Colors.exerciseSessionBackground
        // Only the right tiles wait for each other, from top to bottom.
        let turn = isRight == true ? (0..<position).count { self.isRight(at: $0) == true } : 0

        return HStack(spacing: 10) {
            Text(position + 1, format: .number)
                .foregroundStyle(color ?? Color(white: colorScheme == .dark ? 0.36 : 0.62))
                .contentTransition(.numericText(value: Double(position)))
                .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: position)
                .frame(minWidth: 12)
            Text(item.text)
                .frame(maxWidth: .infinity, alignment: .leading)
            TileMark(isRight: isRight, color: color ?? ExerciseAnswerBox.neutralBorder(for: colorScheme))
        }
        .modifier(ExerciseAnswerBox(border: color ?? (isHeld ? heldBorder : nil), fill: fill,
                                    isRight: isRight == true, isWrong: isRight == false,
                                    reaction: .choice, reactionDelay: Double(turn) * Self.stagger))
        .background {
            // Solid, so that the tiles below do not show through the held one.
            RoundedRectangle(cornerRadius: ExerciseAnswerBox.cornerRadius)
                .fill(isHeld ? background.mix(with: colorScheme == .dark ? .white : .black, by: 0.05) : background)
                .shadow(color: .black.opacity(isHeld ? (colorScheme == .dark ? 0.5 : 0.18) : 0), radius: 12, y: 6)
                // The tile's own reaction leaves an empty place behind when it is graded.
                .opacity(isRight == nil ? 1 : 0)
        }
        .scaleEffect(isHeld && !reduceMotion ? 1.03 : 1)
        .animation(reduceMotion ? nil : .spring(duration: 0.25, bounce: 0.3), value: isHeld)
        .overlay(alignment: .trailing) {
            Color.clear
                .frame(maxWidth: dragsByHandleOnly ? 60 : .infinity, maxHeight: .infinity)
                .contentShape(.rect)
                .gesture(drag(item.id), isEnabled: isEnabled)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.text)
        .accessibilityValue(accessibilityValue(at: position, isRight: isRight))
        .accessibilityActions {
            if isEnabled, position > 0 {
                Button("Move up") { move(item.id, by: -1) }
            }
            if isEnabled, position < answer.count - 1 {
                Button("Move down") { move(item.id, by: 1) }
            }
        }
    }

    private func drag(_ id: String) -> some Gesture {
        // Global, because the tile itself moves along with the finger.
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .updating($isTouching) { _, isTouching, _ in isTouching = true }
            .onChanged { value in
                let distance = value.translation.height
                if held == nil, let position = answer.firstIndex(of: id) {
                    held = HeldTile(id: id, start: top(of: id, at: position) - distance)
                }
                // A second finger cannot take another tile.
                guard held?.id == id else { return }
                held?.translation = distance
                guard let top = held?.top else { return }
                let order = TileOrder.moving(id, to: top, in: answer, heights: heights, spacing: Self.spacing)
                if order != answer { answer = order }
            }
    }

    private func move(_ id: String, by step: Int) {
        guard let position = answer.firstIndex(of: id), answer.indices.contains(position + step) else { return }
        answer.swapAt(position, position + step)
    }

    /// Where a tile belongs on screen: under the finger, or at its place in the answer.
    private func top(of id: String, at position: Int) -> CGFloat {
        if let held, held.id == id { return held.top }
        return TileOrder.top(of: position, heights: answer.map { heights[$0, default: 0] }, spacing: Self.spacing)
    }

    private func layoutTop(at index: Int) -> CGFloat {
        TileOrder.top(of: index, heights: items.map { heights[$0.id, default: 0] }, spacing: Self.spacing)
    }

    private var moveAnimation: Animation? { reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.2) }

    private var heldBorder: Color { Color(white: colorScheme == .dark ? 0.42 : 0.6) }

    private func zIndex(at position: Int, isHeld: Bool) -> Double {
        if isHeld { return Double(items.count + 1) }
        // A right tile jumps in front of the one above it.
        return isRight(at: position) == true ? Double(position + 1) : 0
    }

    /// Nil until the answer is graded.
    private func isRight(at position: Int) -> Bool? {
        guard let correctOrder, correctOrder.indices.contains(position), answer.indices.contains(position) else { return nil }
        return correctOrder[position] == answer[position]
    }

    private func accessibilityValue(at position: Int, isRight: Bool?) -> Text {
        switch isRight {
        case nil: Text("Position \(position + 1) of \(items.count)")
        case true?: Text("Position \(position + 1), correct")
        case false?: Text("Position \(position + 1), incorrect")
        }
    }
}

#if DEBUG
#Preview("Ordering — Dark") { OrderingPreview().preferredColorScheme(.dark) }
#Preview("Ordering — Light") { OrderingPreview().preferredColorScheme(.light) }

/// Drag the tiles, then tap the button to grade them.
private struct OrderingPreview: View {
    @State private var answer = ["a", "b", "c", "d", "e"]
    @State private var isGraded = false

    var body: some View {
        VStack(alignment: .leading, spacing: RevioDesign.Spacing.section) {
            ExerciseQuestionText(question: "Put the steps in order")
            OrderingExerciseView(
                items: [ExerciseOption(id: "a", text: "Chlorophyll absorbs light"),
                        ExerciseOption(id: "b", text: "Glucose is made"),
                        ExerciseOption(id: "c", text: "Water is split, and the oxygen in it is released into the air"),
                        ExerciseOption(id: "d", text: "ATP is made"),
                        ExerciseOption(id: "e", text: "Carbon dioxide is captured")],
                answer: $answer,
                correctOrder: isGraded ? ["a", "c", "d", "e", "b"] : nil
            )
            .disabled(isGraded)
            Spacer()
            Button(isGraded ? "Try again" : "Check") { isGraded.toggle() }
                .modifier(ExercisePrimaryActionStyle())
        }
        .padding()
        .background(RevioDesign.Colors.exerciseSessionBackground.ignoresSafeArea())
    }
}
#endif
