import SwiftUI

struct ExerciseHomeHeader: ToolbarContent {
    let xpTotal: Int?

    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            MascotDestination(size: 38)
        }
        .sharedBackgroundVisibility(.hidden)

        if let xpTotal {
            ToolbarItem(placement: .principal) {
                XPCount(count: xpTotal)
            }
            .sharedBackgroundVisibility(.hidden)
        }

        ToolbarItem(placement: .topBarTrailing) {
            NavigationLink {
                StreakView()
            } label: {
                Image("HomeFlame")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 38, height: 38)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Streak")
        }
        .sharedBackgroundVisibility(.hidden)
    }
}
