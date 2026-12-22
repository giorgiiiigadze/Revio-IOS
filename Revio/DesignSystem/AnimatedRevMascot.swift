import RiveRuntime
import SwiftUI

enum MascotReaction: String, CaseIterable {
    case happy, angry, surprised, sad, confused, wave
}

/// A single data-bound Rive mascot shared by Revio's screens.
struct AnimatedRevMascot: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var animation: Rive?
    @State private var instance: ViewModelInstance?

    var size: CGFloat = 92
    var reaction: MascotReaction? = nil
    var reactionID: String? = nil

    var body: some View {
        Group {
            if let animation, !reduceMotion {
                RiveUIViewRepresentable(rive: animation)
            } else {
                Image("RevMascot")
                    .resizable()
                    .scaledToFit()
            }
        }
        .frame(width: size, height: size)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: reduceMotion) {
            animation = nil
            instance = nil
            guard !reduceMotion else { return }
            do {
                let worker = try await Worker()
                let file = try await File(source: .local("Mascot", .main), worker: worker)
                let board = try await file.createArtboard()
                let model = try await file.createViewModelInstance(.viewModelDefault(from: .artboardDefault(board)))
                let machine = try await board.createStateMachine(binding: model)
                let rive = try await Rive(file: file, artboard: board, stateMachine: machine)
                try Task.checkCancellation()
                instance = model
                animation = rive
            } catch {
                // Continue displaying the static mascot if playback is unavailable.
            }
        }
        .onChange(of: reactionID) { _, _ in playReaction() }
        .onChange(of: reaction) { _, _ in
            if reactionID == nil { playReaction() }
        }
    }

    private func playReaction() {
        guard !reduceMotion, let reaction, let instance else { return }
        instance.fire(trigger: TriggerProperty(path: reaction.rawValue))
    }
}

#Preview("Mascot reactions") {
    @Previewable @State var reaction: MascotReaction? = nil
    @Previewable @State var reactionID = UUID().uuidString
    VStack(spacing: 24) {
        AnimatedRevMascot(size: 200, reaction: reaction, reactionID: reactionID)
        ForEach(MascotReaction.allCases, id: \.self) { value in
            Button(value.rawValue.capitalized) {
                reaction = value
                reactionID = UUID().uuidString
            }
        }
    }
}
