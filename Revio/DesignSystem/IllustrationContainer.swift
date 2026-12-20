import SwiftUI

struct IllustrationContainer: View {
    let title: String
    var illustrationName: String? = nil
    var progress: Double? = nil
    var progressLabel: String? = nil
    var height: CGFloat = 180
    var cornerRadius: CGFloat = 0

    private let iconSize: CGFloat = 30

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Rectangle()
                    .fill(.white)
                    .frame(width: iconSize, height: iconSize)
                    .accessibilityHidden(true)

                Text(title)
                    .font(.custom("Sansation-Bold", size: 20, relativeTo: .title3))
                    .accessibilityAddTraits(.isHeader)
            }

            Spacer(minLength: 8)

            if let progress {
                VStack(alignment: .leading, spacing: 8) {
                    if let progressLabel {
                        Text(progressLabel)
                            .font(.system(size: 14))
                            .fontWeight(.bold)
                    }

                    ExerciseProgressTrack(progress: progress, fillColor: .white,
                                          barHeight: 10, showsEdge: false, trackOpacity: 0.5)
                        .accessibilityLabel("Progress")
                        .accessibilityValue(Text(min(max(progress, 0), 1), format: .percent))
                }
            }
        }
        .foregroundStyle(.white)
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(width: height * 2, height: height)
        .background { background }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
    }

    private var background: some View {
        GeometryReader { geometry in
            ZStack {
                RevioDesign.Colors.brand

                if let illustrationName {
                    Image(illustrationName)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .clipped()

                    LinearGradient(colors: [.black.opacity(0.5), .clear, .black.opacity(0.55)],
                                   startPoint: .top, endPoint: .bottom)
                }
            }
            .accessibilityHidden(true)
        }
    }
}

#Preview("Illustration Container — Progress", traits: .sizeThatFitsLayout) {
    IllustrationContainer(title: "First Schedule", progress: 0.65, progressLabel: "13 of 20 completed")
        .padding(20)
        .background(RevioDesign.Colors.tabPageBackground)
        .preferredColorScheme(.dark)
}

#Preview("Illustration Container — No Progress", traits: .sizeThatFitsLayout) {
    IllustrationContainer(title: "Learn")
        .padding(20)
        .background(RevioDesign.Colors.tabPageBackground)
        .preferredColorScheme(.dark)
}
