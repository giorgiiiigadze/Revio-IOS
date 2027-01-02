import SwiftUI

// Resolve the landing point in the welcome screen's coordinate space, even
// when the headline wraps or the user scrolls at larger text sizes.
struct RevLandingPoint: PreferenceKey {
    static var defaultValue: Anchor<CGPoint>? { nil }

    static func reduce(value: inout Anchor<CGPoint>?, nextValue: () -> Anchor<CGPoint>?) {
        value = nextValue() ?? value
    }
}

struct OnboardingPersonalizationView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let isVisible: Bool
    let question: OnboardingQuestion
    @Binding var selectedAnswerID: String?
    let progress: Double
    let onBack: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            OnboardingProgressHeader(
                progress: isVisible ? progress : 0,
                fillDelay: isVisible ? 0.12 : 0,
                onBack: onBack
            )
            .background(Color.white)
            .opacity(isVisible ? 1 : 0)
            .animation(reveal(after: 0.16), value: isVisible)

            ScrollViewReader { reader in
                ScrollView {
                    VStack(alignment: .leading, spacing: RevioDesign.Spacing.section) {
                        headline

                        ZStack(alignment: .topLeading) {
                            if isVisible {
                                OnboardingQuestionView(question: question, selectedAnswerID: $selectedAnswerID)
                                    .id(question.id)
                                    .transition(.asymmetric(
                                        insertion: .opacity.combined(with: .offset(y: 12)),
                                        removal: .opacity
                                    ))
                            }
                        }
                        .animation(answerMotion, value: question.id)
                        .animation(answerMotion, value: isVisible)
                    }
                    .frame(maxWidth: RevioDesign.Size.contentMaxWidth, alignment: .leading)
                    .padding(.horizontal, RevioDesign.Spacing.page)
                    .padding(.top, RevioDesign.Spacing.section)
                    .padding(.bottom, RevioDesign.Spacing.xxLarge)
                    .frame(maxWidth: .infinity)
                    .id("questionTop")
                }
                .scrollBounceBehavior(.basedOnSize)
                .onChange(of: question.id) {
                    reader.scrollTo("questionTop", anchor: .top)
                }
            }
        }
        .allowsHitTesting(isVisible)
        .accessibilityHidden(!isVisible)
    }

    private var headline: some View {
        HStack(alignment: .top, spacing: RevioDesign.Spacing.large) {
            Color.clear
                .frame(width: 48, height: 48)
                .anchorPreference(key: RevLandingPoint.self, value: .center) { $0 }

            ZStack(alignment: .leading) {
                Text(question.prompt)
                    .font(.custom("Sansation-Bold", size: 20, relativeTo: .title3))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .id(question.id)
                    .transition(.opacity)
            }
            .frame(minHeight: 48)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: question.id)
            .offset(y: isVisible ? 0 : 12)
            .opacity(isVisible ? 1 : 0)
            .animation(reveal(after: 0.12), value: isVisible)
        }
    }

    private var answerMotion: Animation? {
        reduceMotion ? nil : .easeOut(duration: 0.28).delay(isVisible ? 0.12 : 0)
    }

    private func reveal(after delay: Double) -> Animation? {
        guard !reduceMotion else { return nil }
        return isVisible ? .easeOut(duration: 0.28).delay(delay) : .easeOut(duration: 0.16)
    }
}

#Preview("Personalization") {
    @Previewable @State var answer: String?
    WelcomeView(
        stage: .constant(.question(0)),
        question: OnboardingQuestion.placeholders[0],
        selectedAnswerID: $answer,
        progress: 0.07,
        onContinue: {}
    )
}
