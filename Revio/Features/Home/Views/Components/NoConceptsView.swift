import SwiftUI

/// Shared by Home and Library so a new account always has a way to add its first material.
struct NoConceptsView: View {
    let systemImage: String
    let addMaterial: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("No concepts yet", systemImage: systemImage)
        } description: {
            Text("Add study material to generate concepts and exercises.")
        } actions: {
            Button("Add study material", action: addMaterial)
                .buttonStyle(.bordered)
        }
    }
}
