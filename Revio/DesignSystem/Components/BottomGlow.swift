import SwiftUI

/// A soft glow rising from the bottom of the screen.
struct BottomGlow: View {
    private let colors: [Color]
    private let height: CGFloat
    private let opacity: Double

    init(color: Color = Color("LaunchBlue"), height: CGFloat = 200) {
        self.init(colors: [color, color], height: height)
    }

    init(colors: [Color], height: CGFloat = 200, opacity: Double = 0.25) {
        self.colors = colors
        self.height = height
        self.opacity = opacity
    }

    var body: some View {
        Color.clear
            .overlay(alignment: .bottom) {
                LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing)
                    .frame(height: height)
                    .mask {
                        LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                    }
                    .opacity(opacity)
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
