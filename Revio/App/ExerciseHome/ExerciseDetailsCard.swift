import SwiftUI

struct ExerciseDetailsCard<Destination: View>: View {

    let exercise: HomeExercise
    let palette: RevioBadgePalette
    var resumesSession = false
    var usesCompactSpacing = false
    var onEndSession: (() -> Void)?
    @ViewBuilder let start: () -> Destination

    @ScaledMetric(relativeTo: .body)
    private var stepBadgeSize: CGFloat = 36

    var body: some View {
        let highlightsReview = exercise.isAvailableNow && !resumesSession

        VStack(alignment: .leading, spacing: usesCompactSpacing ? 10 : 14) {

            // MARK: - Header

            HStack {
                ExerciseSubjectBadge(subject: exercise.sourceTitle)

                if let onEndSession {
                    Spacer(minLength: 8)
                    Button("End session", systemImage: "xmark", action: onEndSession)
                        .labelStyle(.iconOnly)
                        .font(.body)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                        .buttonStyle(.plain)
                }
            }
            .padding(.top, usesCompactSpacing ? 4 : 8)

            // MARK: - Question

            Text(exercise.exercise.question)
                .font(RevioDesign.Typography.authAction)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            // MARK: - Exercise Steps

            VStack(alignment: .leading, spacing: usesCompactSpacing ? 8 : 10) {
                step(exercise.firstStepTitle)

                step(
                    exercise.exercise.content == .flashcard
                        ? "Rate your recall"
                        : "Review feedback"
                )
            }

            // MARK: - Start Button

            NavigationLink(destination: start) {
                Text(actionTitle)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(
                RevioPrimaryButtonStyle(
                    font: RevioDesign.Typography.authAction,
                    face: palette.base,
                    edge: palette.dark,
                    foreground: palette.foreground
                )
            )
        }
        .padding(.horizontal, 14)
        .padding(.vertical, usesCompactSpacing ? 12 : 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(ExerciseCardBorder(accent: highlightsReview ? palette.base : nil))
    }

    private var actionTitle: LocalizedStringKey {
        if resumesSession { return "Resume session" }
        return exercise.isAvailableNow ? "Due for review" : "Start Exercise"
    }

    // MARK: - Step Component

    private func step(_ title: String) -> some View {
        let badgeSize = usesCompactSpacing ? stepBadgeSize * 5 / 6 : stepBadgeSize

        return HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 10)
                .fill(HomePalette.surface)
                .frame(width: badgeSize, height: badgeSize)
                .accessibilityHidden(true)

            Text(title)
                .font(RevioDesign.Typography.authAction)
        }
    }
}

struct ExerciseCardBorder: ViewModifier {
    var accent: Color?
    var cornerRadius: CGFloat = 42
    var lineWidth: CGFloat = 2

    func body(content: Content) -> some View {
        content.background {
            RoundedRectangle(cornerRadius: cornerRadius)
                .strokeBorder(accent ?? HomePalette.border, lineWidth: lineWidth)
        }
    }
}

// MARK: - Colors

private enum HomePalette {
    static let surface = Color("HomeStepSurface")

    static let border = Color(
        red: 179.0 / 255,
        green: 179.0 / 255,
        blue: 179.0 / 255
    )
    .opacity(0.6)
}

// MARK: - Preview

#if DEBUG
#Preview("Exercise Details") {
    NavigationStack {
        if let sample = homePreviewExercises.first {
            ExerciseDetailsCard(exercise: sample, palette: .forBadge(sample.conceptTitle)) {
                Text(sample.exercise.question)
                    .padding()
            }
            .padding(.horizontal, 21)
            .foregroundStyle(.primary)
            .frame(
                maxWidth: .infinity,
                maxHeight: .infinity
            )
            .background(
                RevioDesign.Colors.tabPageBackground
                    .ignoresSafeArea()
            )
        }
    }
    .preferredColorScheme(.dark)
}
#endif
