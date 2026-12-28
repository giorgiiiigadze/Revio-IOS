import SwiftUI

/// Shows the XP a session earned, then pours it into the brain being filled.
struct XPReward: View {
    let earned: Int
    let loadTotal: () async -> Int?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shownTotal: Int?

    var body: some View {
        let points = XP.inCurrentBrain(total: shownTotal ?? 0)

        VStack(spacing: RevioDesign.Spacing.medium) {
            // Stays gray while the total loads. If that fails, the amount earned still shows.
            BrainMeter(fill: Double(points) / Double(XP.perBrain), height: 120)

            Text("+\(earned) XP")
                .font(RevioDesign.Typography.authTitle)
                .foregroundStyle(RevioDesign.Colors.xpText)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, RevioDesign.Spacing.medium)
        .task { await pour() }
    }

    private func pour() async {
        guard shownTotal == nil, let total = await loadTotal() else { return }
        // Counting up needs a gain; a range that runs backwards would crash.
        guard !reduceMotion, earned > 0, total > 0 else {
            shownTotal = total
            return
        }
        // Long sessions only replay their last two brains.
        let start = max(0, total - min(earned, XP.perBrain * 2))
        shownTotal = start
        for next in start..<total {
            let justFilled = next > start && XP.inCurrentBrain(total: next) == XP.perBrain
            try? await Task.sleep(for: .milliseconds(justFilled ? 1200 : 200))
            guard !Task.isCancelled else {
                shownTotal = total
                return
            }
            shownTotal = next + 1
        }
    }
}

#if DEBUG
#Preview("XP Reward") {
    @Previewable @State var run = 0

    VStack(spacing: 24) {
        XPReward(earned: 6) { 13 }
            .id(run)
        Button("Replay") { run += 1 }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(RevioDesign.Colors.tabPageBackground)
    .preferredColorScheme(.dark)
}
#endif
