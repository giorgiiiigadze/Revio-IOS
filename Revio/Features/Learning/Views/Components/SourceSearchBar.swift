import SwiftUI

/// A kind of material the learner can add from the source search bar.
nonisolated enum SourceOption: CaseIterable, Identifiable {
    case pdf, youtube, note, image, website

    var id: Self { self }

    var title: String {
        switch self {
        case .pdf: "Upload PDF"
        case .youtube: "Paste YouTube URL"
        case .note: "Paste Note"
        case .image: "Image"
        case .website: "Website URL"
        }
    }

    /// The others need upload support that the app and server do not have yet.
    var isAvailable: Bool { self == .note }

    var systemImage: String {
        switch self {
        case .pdf: "doc.fill"
        case .youtube: "play.rectangle.fill"
        case .note: "note.text"
        case .image: "photo.fill"
        case .website: "globe"
        }
    }
}

/// Liquid Glass field for asking Revio what to study. The plus button reveals the kinds of source to add.
struct SourceSearchBar: View {
    @Binding var text: String
    @Binding var showsOptions: Bool
    var placeholder = "What do you want to study?"
    let select: (SourceOption) -> Void
    let submit: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var isFocused: Bool
    @Namespace private var glass

    private let optionSpacing = RevioDesign.Spacing.small
    private var hasText: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        // Kept below the gap between options, so their glass only merges while they move.
        GlassEffectContainer(spacing: optionSpacing - 2) {
            VStack(alignment: .leading, spacing: optionSpacing) {
                if showsOptions {
                    ForEach(SourceOption.allCases) { option in
                        optionButton(option)
                    }
                }
                field
                    .padding(.top, showsOptions ? optionSpacing : 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        // Leaves room for the text and keyboard once there is something to send.
        .onChange(of: hasText) {
            if hasText { withAnimation(reduceMotion ? nil : .bouncy) { showsOptions = false } }
        }
    }

    private func optionButton(_ option: SourceOption) -> some View {
        Button {
            select(option)
            if option == .note { isFocused = true }
        } label: {
            HStack(spacing: RevioDesign.Spacing.small) {
                Image(systemName: option.systemImage)
                    .frame(width: 22)
                    .accessibilityHidden(true)
                Text(option.title)
                if !option.isAvailable {
                    Text("Soon")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .font(RevioDesign.Typography.authPrompt)
            .padding(.leading, RevioDesign.Spacing.medium)
            .padding(.trailing, RevioDesign.Spacing.large)
            .frame(minHeight: RevioDesign.Size.controlMinHeight)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!option.isAvailable)
        .glassEffect(.regular.interactive(option.isAvailable), in: Capsule())
        .glassEffectID(option, in: glass)
    }

    private var field: some View {
        HStack(alignment: .bottom, spacing: 0) {
            iconButton("plus", label: showsOptions ? "Hide source options" : "Show source options") {
                withAnimation(reduceMotion ? nil : .bouncy) { showsOptions.toggle() }
            }

            TextField(placeholder, text: $text, axis: .vertical)
                .font(RevioDesign.Typography.answer)
                .lineLimit(1...5)
                .multilineTextAlignment(text.isEmpty && !isFocused ? .center : .leading)
                .focused($isFocused)
                .padding(.vertical, RevioDesign.Spacing.medium)
                .frame(minHeight: buttonSize)

            // Keeps its space while hidden, so the placeholder stays centered.
            iconButton("arrow.up.circle.fill", label: "Send", action: submit)
                .opacity(hasText ? 1 : 0)
                .disabled(!hasText)
                .accessibilityHidden(!hasText)
        }
        .padding(.horizontal, RevioDesign.Spacing.xSmall)
        .padding(.vertical, RevioDesign.Spacing.xSmall)
        .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: RevioDesign.Radius.card))
        .glassEffectID("field", in: glass)
    }

    private let buttonSize: CGFloat = 48

    private func iconButton(_ systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.title2)
                .frame(width: buttonSize, height: buttonSize)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

#if DEBUG
private struct SourceSearchBarPreview: View {
    @State private var text = ""
    @State var showsOptions = true
    var showsContent = false

    var body: some View {
        ScrollView {
            if showsContent {
                // Something colorful to scroll behind the glass.
                VStack(spacing: RevioDesign.Spacing.large) {
                    ForEach(0..<10, id: \.self) { index in
                        RoundedRectangle(cornerRadius: RevioDesign.Radius.xLarge)
                            .fill([Color.blue, .green, .orange, .purple][index % 4].gradient)
                            .frame(height: 120)
                    }
                }
                .padding(RevioDesign.Spacing.xLarge)
            }
        }
        .frame(maxWidth: .infinity)
        .background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            SourceSearchBar(text: $text, showsOptions: $showsOptions,
                            select: { _ in }, submit: { text = "" })
                .padding(.horizontal, RevioDesign.Spacing.page)
                .padding(.bottom, RevioDesign.Spacing.medium)
        }
    }
}

#Preview("Options open — Dark") {
    SourceSearchBarPreview()
        .preferredColorScheme(.dark)
}

#Preview("Options closed — Dark") {
    SourceSearchBarPreview(showsOptions: false)
        .preferredColorScheme(.dark)
}

#Preview("Options open — Light") {
    SourceSearchBarPreview()
        .preferredColorScheme(.light)
}

#Preview("Over content — Dark") {
    SourceSearchBarPreview(showsContent: true)
        .preferredColorScheme(.dark)
}
#endif
