import SwiftUI

/// A raised tile with a word or a part of one, coloured once the answer is graded.
struct WordTile: View {
    @Environment(\.colorScheme) private var colorScheme

    static let cornerRadius: CGFloat = 14

    let text: String
    var color: Color? = nil
    var size = Size.large
    let action: () -> Void

    enum Size {
        case large
        /// Fits between the words of a text.
        case inline

        var padding: CGFloat { self == .large ? 18 : 15 }
        var height: CGFloat {
            self == .large ? RevioDesign.Size.buttonMinHeight : RevioDesign.Size.controlMinHeight - RevioDesign.Size.buttonDepth
        }
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Self.cornerRadius)
        let background = RevioDesign.Colors.exerciseSessionBackground
        // Darker than the letters, so they stand out from the outline.
        let edge = color.map { colorScheme == .dark ? $0.mix(with: .black, by: 0.3) : $0 }
            ?? Color(white: colorScheme == .dark ? 0.27 : 0.8)
        Button(action: action) {
            WordTileLabel(text: text, size: size)
                .foregroundStyle(color ?? .primary)
                .background(color.map { background.mix(with: $0, by: 0.1) } ?? background, in: shape)
                .overlay { shape.strokeBorder(edge, lineWidth: 2) }
        }
        .buttonStyle(RevioRaisedContainerButtonStyle(
            cornerRadius: Self.cornerRadius, depth: RevioDesign.Size.buttonDepth, edge: edge))
    }
}

/// Only the text, in the size of its tile.
struct WordTileLabel: View {
    let text: String
    var size = WordTile.Size.large

    var body: some View {
        Text(text)
            .font(RevioDesign.Typography.answer)
            .padding(.horizontal, size.padding)
            .padding(.vertical, size == .large ? 10 : 6)
            .frame(minHeight: size.height)
    }
}
