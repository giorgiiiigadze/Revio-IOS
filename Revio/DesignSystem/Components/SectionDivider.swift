import SwiftUI

struct SectionDivider: View {
    var title: String? = nil

    var body: some View {
        HStack(spacing: RevioDesign.Spacing.large) {
            if let title, !title.isEmpty {
                line

                Text(title)
                    .font(.custom("Sansation-Regular", size: 17, relativeTo: .body))
                    .multilineTextAlignment(.center)
                    .layoutPriority(1)
            }

            line
        }
    }

    private var line: some View {
        Rectangle()
            .fill(.secondary.opacity(0.55))
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}

#Preview("Section Divider", traits: .sizeThatFitsLayout) {
    VStack(spacing: RevioDesign.Spacing.xxLarge) {
        SectionDivider(title: "Coming Up")
        SectionDivider()
    }
    .frame(width: 360)
    .padding(RevioDesign.Spacing.xLarge)
    .background(RevioDesign.Colors.tabPageBackground)
    .preferredColorScheme(.dark)
}
