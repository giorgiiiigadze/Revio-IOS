import SwiftUI

struct ExerciseHomeHeader: ToolbarContent {
    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            MascotDestination(size: 38)
        }
        .sharedBackgroundVisibility(.hidden)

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
