import SwiftUI

struct ExerciseHomeHeader: ToolbarContent {
    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            MascotDestination(size: 38)
        }
        .sharedBackgroundVisibility(.hidden)

        ToolbarItem(placement: .topBarTrailing) {
            Button("2") {}
                .accessibilityLabel("Placeholder 2")
        }
    }
}
