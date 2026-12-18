import SwiftUI

struct StreakView: View {
    var body: some View {
        VStack(spacing: RevioDesign.Spacing.medium) {
            Image("HomeFlame")
                .resizable()
                .scaledToFit()
                .frame(width: 80, height: 80)
                .accessibilityHidden(true)

            Text("Practice streak")
                .font(RevioDesign.Typography.authTitle)
                .accessibilityAddTraits(.isHeader)

            Text("Streak tracking is coming soon.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(RevioDesign.Spacing.large)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
        .navigationTitle("Streak")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }
}
