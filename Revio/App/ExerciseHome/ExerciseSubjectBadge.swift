import SwiftUI

struct ExerciseSubjectBadge: View {

    let subject: String

    var body: some View {
        HStack(alignment: .center, spacing: 5) {

            Image(systemName: subjectIcon)
                .font(.system(size: 11, weight: .medium))
                .accessibilityHidden(true)

            Text(subject)
                .font(.caption2.weight(.semibold))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .overlay {
            Capsule()
                .strokeBorder(.foreground.opacity(0.25), lineWidth: 1)
        }
    }

    private var subjectIcon: String {
        let title = subject.lowercased()
        let words = Set(title.split { !$0.isLetter }.map(String.init))
        if title.contains("machine learning") || !words.isDisjoint(with: ["ai", "neural"]) { return "brain.head.profile" }
        if !words.isDisjoint(with: ["math", "mathematics", "algebra", "calculus", "geometry", "statistics"]) { return "function" }
        if !words.isDisjoint(with: ["coding", "programming", "swift", "python", "computer"]) { return "chevron.left.forwardslash.chevron.right" }
        if !words.isDisjoint(with: ["biology", "ecology", "botany"]) { return "leaf.fill" }
        if !words.isDisjoint(with: ["chemistry", "physics", "science"]) { return "atom" }
        if !words.isDisjoint(with: ["history", "civilization"]) { return "clock.arrow.circlepath" }
        if !words.isDisjoint(with: ["geography", "geology", "earth"]) { return "globe.europe.africa.fill" }
        if !words.isDisjoint(with: ["language", "languages", "english", "literature"]) { return "text.book.closed.fill" }
        if !words.isDisjoint(with: ["art", "design", "drawing"]) { return "paintpalette.fill" }
        if words.contains("music") { return "music.note" }
        return "book.fill"
    }
}

#if DEBUG
#Preview("Exercise Subject Badge") {
    VStack(alignment: .leading, spacing: 12) {
        ExerciseSubjectBadge(subject: "Machine Learning")
        ExerciseSubjectBadge(subject: "Calculus")
        ExerciseSubjectBadge(subject: "Biology")
        ExerciseSubjectBadge(subject: "History")
    }
        .foregroundStyle(.white)
        .padding(24)
        .background(RevioDesign.Colors.tabPageBackground)
        .preferredColorScheme(.dark)
}
#endif
