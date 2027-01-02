import SwiftUI

/// A text whose blanks are typed in place. Graded blanks look like the tiles of the word tiles exercise.
struct TypedBlanksView: View {
    /// The text before, between and after the blanks.
    let segments: [String]
    /// One entry for each blank, empty until something is typed.
    @Binding var answer: [String]
    /// Whether each blank is right. Nil until the answer is graded.
    var results: [Bool]? = nil
    /// Ignores typing without disabling the fields, which would close the keyboard and drop the buttons.
    var isLocked = false
    /// Puts the keyboard away while something covers the exercise.
    var isCovered = false
    /// Turns false once the next exercise needs no typing in blanks, so the keyboard leaves with this one.
    var keepsKeyboard: () -> Bool = { true }

    /// Lower than a tile, so the lines read as one text.
    @ScaledMetric(relativeTo: .body) private var lineHeight: CGFloat = 36
    @FocusState private var focused: Int?
    /// The blank to return to when the page is no longer covered.
    @State private var lastFocused = 0

    var body: some View {
        BlankPassageView(segments: segments, lineHeight: lineHeight, lineSpacing: RevioDesign.Spacing.xSmall) { index in
            TypedBlank(
                index: index,
                count: segments.count - 1,
                height: lineHeight,
                text: text(at: index),
                isRight: results.flatMap { $0.indices.contains(index) ? $0[index] : nil },
                isLocked: isLocked,
                focused: $focused,
                moveOn: { focused = BlankPassage.nextEmpty(after: index, in: answer) ?? index }
            )
        }
        .onAppear {
            if !isLocked, !isCovered { focused = BlankPassage.nextEmpty(after: -1, in: answer) ?? 0 }
        }
        .onChange(of: focused) { if let focused { lastFocused = focused } }
        .onChange(of: isCovered) { focused = isCovered || isLocked ? nil : lastFocused }
        .onChange(of: keepsKeyboard()) { _, keeps in
            if !keeps { focused = nil }
        }
    }

    private func text(at index: Int) -> Binding<String> {
        Binding(
            get: { answer.indices.contains(index) ? answer[index] : "" },
            set: { if answer.indices.contains(index) { answer[index] = $0 } }
        )
    }
}

/// A line to type on, as wide as its text.
private struct TypedBlank: View {
    let index: Int
    let count: Int
    let height: CGFloat
    @Binding var text: String
    let isRight: Bool?
    let isLocked: Bool
    let focused: FocusState<Int?>.Binding
    /// Return goes to the next empty blank.
    let moveOn: () -> Void

    @ScaledMetric(relativeTo: .body) private var minWidth: CGFloat = 80
    @State private var draft = ""

    var body: some View {
        let color = isRight.map { $0 ? RevioDesign.Colors.correctAnswer : RevioDesign.Colors.incorrectAnswerBorder }
        let delay = isRight == nil ? 0 : Double(index) * AnswerReaction.stagger

        // Gives the field its size. The invisible character also counts a space at the end.
        Text(draft + "\u{2060}")
            .font(RevioDesign.Typography.exercisePassage)
            .multilineTextAlignment(.center)
            .padding(.horizontal, RevioDesign.Spacing.small)
            .padding(.vertical, RevioDesign.Spacing.xSmall)
            .frame(minWidth: minWidth, minHeight: height)
            .hidden()
            .accessibilityHidden(true)
            .overlay {
                TextField(label, text: $draft, prompt: Text(verbatim: ""), axis: .vertical)
                    .font(RevioDesign.Typography.exercisePassage)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(color ?? .primary)
                    .submitLabel(.next)
                    .focused(focused, equals: index)
                    // A little wider than the text, so that it never wraps too early.
                    .padding(.horizontal, RevioDesign.Spacing.xSmall)
                    .accessibilityHint(hint)
            }
            .background(alignment: .bottom) {
                if color == nil {
                    BlankLine(isActive: focused.wrappedValue == index && !isLocked,
                              bottomPadding: RevioDesign.Spacing.xSmall)
                }
            }
            .background {
                if let color { WordTileFace(color: color) }
            }
            // Reaches into the space between the lines, so the blank stays easy to tap.
            .contentShape(Rectangle().inset(by: -RevioDesign.Spacing.xSmall))
            .onTapGesture { focused.wrappedValue = index }
            // The blank takes its colour as it starts to move.
            .animation(.linear(duration: 0.03).delay(delay), value: isRight)
            .modifier(AnswerReaction(isCorrect: isRight, delay: delay, cornerRadius: WordTile.cornerRadius))
            .onChange(of: text, initial: true) { draft = text }
            .onChange(of: draft) {
                if isLocked {
                    draft = text
                } else if draft.contains(where: \.isNewline) {
                    draft.removeAll(where: \.isNewline)
                    moveOn()
                } else {
                    text = draft
                }
            }
    }

    private var label: LocalizedStringKey { count == 1 ? "Blank" : "Blank \(index + 1)" }

    private var hint: Text {
        switch isRight {
        case nil: Text(verbatim: "")
        case true?: Text("Correct answer")
        case false?: Text("Incorrect answer")
        }
    }
}
