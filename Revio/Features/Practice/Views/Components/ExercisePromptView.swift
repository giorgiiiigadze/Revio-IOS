import SwiftUI

struct ExercisePromptView: View {
    let type: String
    let question: String

    var body: some View {
        Text(type.replacingOccurrences(of: "_", with: " ").capitalized).font(.headline)
        Text(question).font(.title2)
    }
}
