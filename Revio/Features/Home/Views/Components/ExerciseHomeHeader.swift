import SwiftUI

struct ExerciseHomeHeader: ToolbarContent {
    let auth: AuthService?
    let level: XPLevel?
    let hasStudiedToday: Bool

    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            MascotDestination(size: 38)
        }
        .sharedBackgroundVisibility(.hidden)

        if let level {
            ToolbarItem(placement: .principal) {
                LevelCount(level: level)
            }
            .sharedBackgroundVisibility(.hidden)
        }

        ToolbarItem(placement: .topBarTrailing) {
            NavigationLink {
                StreakView(auth: auth)
            } label: {
                Image("HomeFlame")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 38, height: 38)
                    // Matches the flame on the streak page.
                    .opacity(hasStudiedToday ? 1 : 0.25)
                    .animation(.easeOut(duration: 0.3), value: hasStudiedToday)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Streak")
            .accessibilityValue(hasStudiedToday ? "Studied today" : "Not studied today")
        }
        .sharedBackgroundVisibility(.hidden)
    }
}
