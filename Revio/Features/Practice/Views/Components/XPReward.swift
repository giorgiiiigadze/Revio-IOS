import SwiftUI

/// Shows the XP a session earned, then pours it into the brain, which fills once per level.
struct XPReward: View {
    let earned: Int
    let loadTotal: () async -> Int?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shownTotal: Int?

    var body: some View {
        let level = XPLevel(total: shownTotal ?? 0)
        // A level that was just reached keeps its brain full until the next point.
        let isFull = shownTotal.map(Self.reachesLevel) ?? false

        VStack(spacing: RevioDesign.Spacing.medium) {
            // Stays gray while the total loads. If that fails, the amount earned still shows.
            BrainMeter(fill: isFull ? 1 : level.fraction, height: 120)

            Text("+\(earned) XP")
                .font(RevioDesign.Typography.authTitle)
                .foregroundStyle(RevioDesign.Colors.xpText)

            // Keeps its place while the total loads.
            Text("Level \(level.number)")
                .font(.headline)
                .foregroundStyle(.secondary)
                .contentTransition(.numericText(value: Double(level.number)))
                .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: level.number)
                .opacity(shownTotal == nil ? 0 : 1)
                .accessibilityHidden(shownTotal == nil)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, RevioDesign.Spacing.medium)
        .task { await pour() }
    }

    /// More points than this would take too long to count.
    private static let longestReplay = 20

    private nonisolated static func reachesLevel(_ total: Int) -> Bool {
        total > 0 && XPLevel(total: total).xp_into_level == 0
    }

    private func pour() async {
        guard shownTotal == nil, let total = await loadTotal() else { return }
        // Counting up needs a gain; a range that runs backwards would crash.
        guard !reduceMotion, earned > 0, total > 0 else {
            shownTotal = total
            return
        }
        // Long sessions only replay their last points.
        let start = max(0, total - min(earned, Self.longestReplay))
        shownTotal = start
        for next in start..<total {
            let justFilled = next > start && Self.reachesLevel(next)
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

    VStack(spacing: RevioDesign.Spacing.xxLarge) {
        XPReward(earned: 6) { 13 }
            .id(run)
        Button("Replay") { run += 1 }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(RevioDesign.Colors.exerciseSessionBackground)
    .preferredColorScheme(.dark)
}
#endif
