import SwiftUI

struct ExerciseCover: View {
    static let cornerRadius: CGFloat = 44
    static let depth = RevioDesign.Size.buttonDepth * 2

    let subject: String
    let palette: RevioBadgePalette
    let position: Int
    let count: Int
    var sessionProgress: CoverSessionProgress?
    var isDueForReview = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Self.cornerRadius)
        let depth = Self.depth
        let highlightsReview = isDueForReview && sessionProgress?.hasStarted != true

        VStack(alignment: .leading, spacing: 12) {

            ExerciseSubjectBadge(subject: subject)

            #if DEBUG
            if let deadline = sessionProgress?.homeResumeDeadline, sessionProgress?.hasStarted == true {
                HStack(spacing: 4) {
                    Text("Off Home in")
                    Text(timerInterval: min(.now, deadline)...deadline, countsDown: true)
                }
                .font(.caption2.monospacedDigit())
                .fixedSize(horizontal: true, vertical: false)
                .accessibilityElement(children: .combine)
            }
            #endif

            Spacer()

            if let sessionProgress, sessionProgress.hasStarted {
                progressCapsule(sessionProgress)
            }
        }
        .padding(18)
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity,
            alignment: .topLeading
        )
        .foregroundStyle(palette.foreground)
        .background(palette.base, in: shape)
        .overlay {
            if highlightsReview {
                shape.strokeBorder(palette.foreground.opacity(0.6), lineWidth: 2)
                    .allowsHitTesting(false)
            }
        }
        .background {
            shape
                .fill(palette.dark)
                .offset(y: depth)
        }
        .padding(.bottom, depth)
    }

    private func progressCapsule(_ sessionProgress: CoverSessionProgress) -> some View {
        let fraction = sessionProgress.fraction
        let remaining = sessionProgress.remainingExercises

        return HStack(spacing: 12) {
            ZStack {
                Circle()
                    .strokeBorder(.foreground.opacity(0.2), lineWidth: 5)
                if fraction > 0 {
                    Circle()
                        .trim(from: 0, to: fraction)
                        .stroke(.foreground, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .padding(2.5)
                        .rotationEffect(.degrees(-90))
                }
            }
            .frame(width: 36, height: 36)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(fraction, format: .percent.precision(.fractionLength(0)))
                    .font(.title3.bold().monospacedDigit())
                Text(remaining == 0 ? "Ready to finish" : remaining == 1 ? "1 exercise left" : "\(remaining) exercises left")
                    .font(.footnote.weight(.medium))
            }
            .accessibilityElement(children: .combine)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .glassEffect(.clear, in: Capsule())
    }
}

#if DEBUG
#Preview("Exercise Cover") {
    ExerciseCover(
        subject: "Machine Learning",
        palette: .blue,
        position: 2,
        count: 3
    )
    .frame(width: 310, height: 360)
    .padding(24)
    .background(RevioDesign.Colors.tabPageBackground)
    .preferredColorScheme(.dark)
}
#endif
