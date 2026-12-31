import SwiftUI

/// An explanation in the learner's own words, spoken or typed.
struct ActiveRecallExerciseView: View {
    let question: String
    @Binding var answer: String
    let isLocked: Bool
    /// Another panel is on top of the page.
    let isCovered: Bool
    /// Nil until the answer is graded.
    var attempt: ExerciseAttempt?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @State private var speech = SpokenAnswerModel { SpeechRecognizer() }
    @FocusState private var isFocused: Bool
    @State private var draft = ""

    private var isListening: Bool { speech.phase == .listening || speech.phase == .finishing }

    var body: some View {
        VStack(spacing: RevioDesign.Spacing.medium) {
            // Aligned to the top, so the button stays under the finger while the box grows.
            HStack(alignment: .top, spacing: RevioDesign.Spacing.small) {
                answerBox
                if speech.problem != .unsupported {
                    // Stays after the answer is sent, so the text does not wrap differently.
                    MicrophoneButton(phase: speech.phase, level: speech.level, action: toggleSpeech)
                        .disabled(isLocked || speech.phase == .finishing)
                        .opacity(isLocked ? 0.45 : 1)
                }
            }
            if !isLocked { problemMessage }
        }
        .frame(maxWidth: .infinity)
        .onChange(of: isFocused) { if isFocused { speech.cancel() } }
        .onChange(of: isLocked) { if isLocked { closeInput() } }
        .onChange(of: isCovered) { if isCovered { closeInput() } }
        // Not on .inactive, which the permission question itself causes.
        .onChange(of: scenePhase) { if scenePhase == .background { speech.cancel() } }
        .onDisappear { speech.cancel() }
    }

    /// The same field as in the fill in the blank exercise, growing with the answer.
    private var answerBox: some View {
        let showsLiveWords = isListening && !answer.isEmpty

        return TextField(
            "Your explanation",
            text: $draft,
            prompt: Text(prompt)
                .foregroundStyle(ExerciseAnswerBox.neutralText(for: colorScheme)),
            axis: .vertical
        )
        .lineLimit(1...10)
        .focused($isFocused)
        .opacity(showsLiveWords ? 0 : 1)
        .overlay {
            if showsLiveWords {
                // Follows the newest words of a long answer, which a text field does not.
                ScrollView {
                    Text(answer).frame(maxWidth: .infinity, alignment: .leading)
                }
                .defaultScrollAnchor(.bottom)
                .scrollBounceBehavior(.basedOnSize)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
        .modifier(ExerciseAnswerBox(border: border, fill: fill, isRight: attempt?.isFullyCorrect == true))
        .onTapGesture { isFocused = true }
        .allowsHitTesting(!isLocked)
        .accessibilityHint(resultHint)
        .onChange(of: answer, initial: true) { draft = answer }
        .onChange(of: draft) {
            if isLocked { draft = answer } else { answer = draft }
        }
    }

    private var prompt: LocalizedStringKey {
        switch speech.phase {
        case .idle: "Explain in your own words"
        case .preparing: "Getting ready…"
        case .listening, .finishing: "Listening…"
        }
    }

    private var border: Color? {
        if let attempt {
            if attempt.isPartial { return RevioDesign.Colors.partialAnswer(for: colorScheme) }
            return attempt.is_correct == true ? RevioDesign.Colors.correctAnswer : RevioDesign.Colors.incorrectAnswerBorder
        }
        return isFocused || isListening ? RevioDesign.Colors.correctAnswer : nil
    }

    private var fill: Color? {
        guard let attempt else { return nil }
        if attempt.isPartial { return RevioDesign.Colors.partialAnswer(for: colorScheme) }
        return attempt.is_correct == true ? RevioDesign.Colors.correctAnswer : RevioDesign.Colors.incorrectAnswerFill
    }

    private var resultHint: LocalizedStringKey {
        guard let attempt else { return "" }
        if attempt.isPartial { return "Partly correct answer" }
        return attempt.is_correct == true ? "Correct answer" : "Incorrect answer"
    }

    @ViewBuilder private var problemMessage: some View {
        switch speech.problem {
        case .microphoneDenied:
            VStack(spacing: 0) {
                message("Revio can’t use the microphone. You can allow it in Settings, or type your answer.")
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .font(RevioDesign.Typography.authAction)
                .buttonStyle(RevioPlainButtonStyle())
            }
        case .unsupported: message("Speaking isn’t available on this device. Type your answer instead.")
        case .nothingHeard: message("I didn’t hear anything. Tap the microphone to try again.")
        case .failed: message("Listening stopped working. Tap the microphone to try again, or type your answer.")
        case nil: EmptyView()
        }
    }

    private func message(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(RevioDesign.Colors.textSecondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func closeInput() {
        speech.cancel()
        isFocused = false
    }

    private func toggleSpeech() {
        guard speech.phase == .idle else { return speech.stop() }
        isFocused = false
        speech.start(draft: answer, hints: SpokenAnswer.hints(from: question)) { answer = $0 }
    }
}

/// An outlined button that matches the answer box beside it.
private struct MicrophoneButton: View {
    let phase: SpokenAnswerModel.Phase
    let level: Double
    let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let cornerRadius: CGFloat = 16
    /// The middle bars move most, like a voice.
    private let bars: [Double] = [0.45, 0.75, 1, 0.75, 0.45]

    private var title: LocalizedStringKey {
        switch phase {
        case .idle: "Speak your answer"
        case .preparing: "Getting ready…"
        case .listening: "Stop listening"
        case .finishing: "Finishing…"
        }
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        let outline = phase == .listening ? RevioDesign.Colors.correctAnswer
            : ExerciseAnswerBox.neutralBorder(for: colorScheme)

        Button(action: action) {
            symbol
                .foregroundStyle(phase == .listening ? RevioDesign.Colors.correctAnswer : RevioDesign.Colors.textPrimary)
                // As tall as the answer box beside it.
                .frame(width: 62, height: 62)
                .overlay { shape.strokeBorder(outline, lineWidth: 2) }
                .contentShape(shape)
        }
        .buttonStyle(RevioPlainButtonStyle())
        .accessibilityLabel(Text(title))
        // Keeps VoiceOver from talking into the recording.
        .accessibilityAddTraits(.startsMediaSession)
        .sensoryFeedback(.impact, trigger: phase == .listening)
    }

    @ViewBuilder private var symbol: some View {
        switch phase {
        case .idle: Image(systemName: "mic.fill").font(.system(size: 24, weight: .semibold))
        case .preparing, .finishing: ProgressView()
        case .listening:
            if reduceMotion {
                Image(systemName: "stop.fill").font(.system(size: 22, weight: .semibold))
            } else {
                HStack(spacing: 4) {
                    ForEach(bars.indices, id: \.self) { index in
                        Capsule().frame(width: 5, height: 7 + 25 * level * bars[index])
                    }
                }
                .animation(.easeOut(duration: 0.12), value: level)
            }
        }
    }
}

#if DEBUG
#Preview("Spoken Explanation") {
    @Previewable @State var answer = ""

    ActiveRecallExerciseView(question: "What are the two main products of photosynthesis?", answer: $answer,
                             isLocked: false, isCovered: false)
        .padding()
        .frame(maxHeight: .infinity, alignment: .top)
        .background(RevioDesign.Colors.exerciseSessionBackground)
        .preferredColorScheme(.dark)
}
#endif
