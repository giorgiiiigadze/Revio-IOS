import SwiftUI

struct ExerciseHomeHeader: ToolbarContent {
    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button("1") {}
                .accessibilityLabel("Placeholder 1")
        }

        ToolbarItem(placement: .topBarTrailing) {
            Button("2") {}
                .accessibilityLabel("Placeholder 2")
        }
    }
}

struct ExerciseHomeMascotMessage: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let charcoal = Color(white: 0.18)
        let bubbleColor: Color = colorScheme == .light ? charcoal : .white
        let textColor: Color = colorScheme == .light ? .white : charcoal

        HStack(spacing: 6) {
            Image("RevMascot")
                .resizable()
                .scaledToFit()
                .frame(width: 50, height: 50)
                .accessibilityHidden(true)

            Text("You've learned it. Now\u{00A0}let's make it stick!")
                .font(.body.weight(.semibold))
                .foregroundStyle(textColor)
                .lineSpacing(2)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .frame(minHeight: 62)
                .background {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(bubbleColor)
                        .overlay(alignment: .leading) {
                            HomeSpeechBubbleTail()
                                .fill(bubbleColor)
                                .frame(width: 16, height: 22)
                                .offset(x: -13, y: 5)
                        }
                        .accessibilityHidden(true)
                }
                .padding(.leading, 13)
        }
        .frame(maxWidth: 390, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct HomeSpeechBubbleTail: Shape {
    func path(in rect: CGRect) -> Path {
        let width = rect.width
        let height = rect.height

        return Path { path in
            path.move(to: CGPoint(x: width, y: 0))
            path.addQuadCurve(to: CGPoint(x: 2, y: height * 0.62),
                              control: CGPoint(x: width * 0.75, y: height * 0.46))
            path.addQuadCurve(to: CGPoint(x: 2, y: height * 0.77),
                              control: CGPoint(x: -1, y: height * 0.69))
            path.addQuadCurve(to: CGPoint(x: width, y: height),
                              control: CGPoint(x: width * 0.45, y: height))
            path.closeSubpath()
        }
    }
}
