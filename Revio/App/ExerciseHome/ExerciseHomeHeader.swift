import SwiftUI

struct ExerciseHomeHeader: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 8) {
            Image("RevMascot")
                .resizable()
                .scaledToFit()
                .frame(width: 42, height: 42)
                .accessibilityHidden(true)

            Text("Let’s make it stick!")
                .font(.custom("Sansation-Bold", size: 15, relativeTo: .body))
                .foregroundStyle(colorScheme == .light ? Color.white : Color.black)
                .padding(.leading, 30)
                .padding(.trailing, 14)
                .padding(.vertical, 12)
                .background {
                    Image("HomeSpeechBubble")
                        .renderingMode(.template)
                        .resizable()
                        .foregroundStyle(colorScheme == .light ? Color(white: 28.0 / 255.0) : Color.white)
                        .accessibilityHidden(true)
                }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 21)
    }
}
