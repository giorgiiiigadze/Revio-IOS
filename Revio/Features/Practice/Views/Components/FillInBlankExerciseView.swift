import SwiftUI

struct FillInBlankExerciseView: View {
    let sentence: String
    @Binding var answer: String
    var body: some View {
        Text(sentence.replacingOccurrences(of: "{{blank}}", with: "______"))
        TextField("Missing word or phrase", text: $answer, axis: .vertical).textFieldStyle(.roundedBorder)
    }
}
