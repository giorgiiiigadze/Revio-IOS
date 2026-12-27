import SwiftUI

struct FlashcardExerciseView: View {
    @Environment(\.colorScheme) private var colorScheme

    let answer: String?
    let explanation: String?
    let revealed: Bool
    let busy: Bool
    let reveal: () -> Void
    let rate: (FlashcardRating) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: RevioDesign.Spacing.medium) {
            Text("Try to recall the answer before revealing it.")
            if revealed {
                if let answer { Text(answer).font(.headline) }
                if let explanation { Text(explanation) }
                Text("How easily did you remember? This is your self-assessment.").font(.subheadline)
                ForEach(FlashcardRating.allCases, id: \.self) { rating in
                    Button(rating.rawValue.capitalized) { rate(rating) }.buttonStyle(.bordered).disabled(busy)
                }
            } else {
                Button(action: reveal) {
                    BusyLabel(title: "Reveal answer", isBusy: busy, tint: colorScheme == .dark ? .black : .white)
                }
                .modifier(ExercisePrimaryActionStyle())
                .allowsHitTesting(!busy)
            }
        }
    }
}
