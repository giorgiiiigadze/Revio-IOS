import SwiftUI

/// A soft color rising from the bottom of the screen. Use it as an overlay on a page's content.
struct BottomGlow: View {
    var color = Color("LaunchBlue")
    var height: CGFloat = 200

    var body: some View {
        Color.clear
            .overlay(alignment: .bottom) {
                LinearGradient(
                    colors: [color.opacity(0), color],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: height)
                .opacity(0.25)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

#Preview("Bottom Glow") {
    RevioDesign.Colors.tabPageBackground
        .ignoresSafeArea()
        .overlay { BottomGlow() }
        .preferredColorScheme(.dark)
}
