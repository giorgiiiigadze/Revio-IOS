import SwiftUI

/// An outlined tile with a word or a part of one, coloured once the answer is graded.
struct WordTile: View {
    static let cornerRadius = RevioDesign.Radius.tile

    let text: String
    var color: Color? = nil
    var size = Size.large
    let action: () -> Void

    enum Size {
        case large
        /// Fits between the words of a text.
        case inline

        var height: CGFloat {
            self == .large ? RevioDesign.Size.buttonMinHeight : RevioDesign.Size.controlMinHeight
        }
    }

    var body: some View {
        Button(action: action) {
            WordTileLabel(text: text, size: size)
                .foregroundStyle(color ?? .primary)
                .background { WordTileFace(color: color) }
        }
        .buttonStyle(RevioPlainButtonStyle())
    }
}

/// The outline and fill of a tile, also used for graded blanks that were typed.
struct WordTileFace: View {
    var color: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let background = RevioDesign.Colors.exerciseSessionBackground
        // Darker than the letters, so they stand out from the outline.
        let border = color.map { colorScheme == .dark ? $0.mix(with: .black, by: 0.3) : $0 }
            ?? Color(.sRGB, white: 128 / 255) // #808080
        RoundedRectangle(cornerRadius: WordTile.cornerRadius)
            .fill(color.map { background.mix(with: $0, by: 0.1) } ?? background)
            .strokeBorder(border, lineWidth: 2)
    }
}

/// Only the text, in the size of its tile.
struct WordTileLabel: View {
    let text: String
    var size = WordTile.Size.large

    var body: some View {
        Text(text)
            .font(RevioDesign.Typography.answer)
            .padding(.horizontal, RevioDesign.Spacing.medium)
            .padding(.vertical, size == .large ? RevioDesign.Spacing.small : RevioDesign.Spacing.xSmall)
            .frame(minWidth: RevioDesign.Size.controlMinHeight, minHeight: size.height)
    }
}

/// The gray container of the tiles to pick from.
struct WordTileContainer: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .padding(RevioDesign.Spacing.medium)
            .frame(maxWidth: .infinity)
            .background(Color(white: colorScheme == .dark ? 0.17 : 0.95),
                        in: RoundedRectangle(cornerRadius: RevioDesign.Radius.tile))
    }
}

/// Holds the place of a used tile in the container, so the others never move.
struct WordTileSlot: View {
    @Environment(\.colorScheme) private var colorScheme

    let text: String
    var size = WordTile.Size.large

    var body: some View {
        WordTileLabel(text: text, size: size)
            .hidden()
            .background(Color(white: colorScheme == .dark ? 0.21 : 0.88),
                        in: RoundedRectangle(cornerRadius: WordTile.cornerRadius))
            .accessibilityHidden(true)
    }
}
