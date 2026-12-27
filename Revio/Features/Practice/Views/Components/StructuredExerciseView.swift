import SwiftUI

extension ExerciseContent {
    var isStructured: Bool {
        switch self {
        case .matching, .ordering, .selectAll, .multiBlank: return true
        default: return false
        }
    }
}

struct StructuredExerciseView: View {
    let content: ExerciseContent
    @Binding var answer: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: RevioDesign.Spacing.medium) {
            switch content {
            case .matching(let left, let right):
                matching(left: left, right: right)
            case .ordering(let items):
                ordering(items)
            case .selectAll(let options):
                selectAll(options)
            case .multiBlank(let segments):
                multiBlank(segments)
            default:
                EmptyView()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func matching(left: [ExerciseOption], right: [ExerciseOption]) -> some View {
        VStack(alignment: .leading, spacing: RevioDesign.Spacing.medium) {
            Text("Match each item with one answer.")
            ForEach(Array(left.enumerated()), id: \.element.id) { index, option in
                VStack(alignment: .leading, spacing: RevioDesign.Spacing.small) {
                    Text(option.text)
                    Picker(option.text, selection: binding(at: index)) {
                        Text("Choose a match").tag("")
                        ForEach(right.filter { item in
                            binding(at: index).wrappedValue == item.id || !answer.contains(item.id)
                        }) { item in
                            Text(item.text).tag(item.id)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(.primary)
                }
            }
        }
    }

    private func ordering(_ items: [ExerciseOption]) -> some View {
        let labels = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0.text) })
        return VStack(alignment: .leading, spacing: RevioDesign.Spacing.small) {
            Text("Use the arrows to put the items in order.")
            ForEach(Array(answer.enumerated()), id: \.element) { index, id in
                let label = labels[id, default: ""]
                HStack(spacing: RevioDesign.Spacing.small) {
                    Text("\(index + 1). \(label)")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    moveButton(label, index: index, offset: -1)
                    moveButton(label, index: index, offset: 1)
                }
            }
        }
    }

    private func moveButton(_ label: String, index: Int, offset: Int) -> some View {
        let destination = index + offset
        let upward = offset < 0
        return Button {
            guard answer.indices.contains(index), answer.indices.contains(destination) else { return }
            answer.swapAt(index, destination)
        } label: {
            Image(systemName: upward ? "chevron.up" : "chevron.down")
                .frame(minWidth: 28, minHeight: 36)
        }
        .buttonStyle(.bordered)
        .disabled(!answer.indices.contains(destination))
        .accessibilityLabel(upward ? "Move up: \(label)" : "Move down: \(label)")
    }

    private func selectAll(_ options: [ExerciseOption]) -> some View {
        VStack(alignment: .leading, spacing: RevioDesign.Spacing.small) {
            Text("Select all that apply.")
            ForEach(options) { option in
                Toggle(option.text, isOn: Binding(
                    get: { answer.contains(option.id) },
                    set: { selected in
                        if selected && !answer.contains(option.id) {
                            answer.append(option.id)
                        } else if !selected {
                            answer.removeAll { $0 == option.id }
                        }
                    }
                ))
                .tint(RevioDesign.Colors.correctAnswer)
            }
        }
    }

    private func multiBlank(_ segments: [String]) -> some View {
        VStack(alignment: .leading, spacing: RevioDesign.Spacing.small) {
            ForEach(segments.indices, id: \.self) { index in
                if !segments[index].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(segments[index])
                }
                if index < segments.count - 1 {
                    TextField("Blank \(index + 1)", text: binding(at: index))
                        .textFieldStyle(.roundedBorder)
                        .accessibilityLabel("Blank \(index + 1)")
                }
            }
        }
    }

    private func binding(at index: Int) -> Binding<String> {
        Binding(
            get: { answer.indices.contains(index) ? answer[index] : "" },
            set: { value in
                guard answer.indices.contains(index) else { return }
                answer[index] = value
            }
        )
    }
}
