import SwiftUI

struct ActiveRecallExerciseView: View {
    @Binding var answer: String
    var body: some View {
        Text("Explain in your own words.")
        TextField("Your explanation", text: $answer, axis: .vertical).lineLimit(4...12).textFieldStyle(.roundedBorder)
    }
}
