import SwiftUI

struct PracticeSessionPresentation: Identifiable {
    let id = UUID()
    let destination: AnyView
}

extension EnvironmentValues {
    @Entry var practiceSessionPresentation: Binding<PracticeSessionPresentation?>? = nil
}

/// Keeps the full-screen session above the tab view, even if its launching row changes.
struct PracticeSessionHost: ViewModifier {
    @State private var presentation: PracticeSessionPresentation?
    var onDismiss: () -> Void = {}

    func body(content: Content) -> some View {
        content
            .environment(\.practiceSessionPresentation, $presentation)
            .fullScreenCover(item: $presentation, onDismiss: onDismiss) { presentation in
                presentation.destination
                    .interactiveDismissDisabled()
            }
    }
}

struct PracticeSessionButton<Destination: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let destination: () -> Destination

    @Environment(\.practiceSessionPresentation) private var presentation

    init(_ title: LocalizedStringKey, @ViewBuilder destination: @escaping () -> Destination) {
        self.title = title
        self.destination = destination
    }

    var body: some View {
        if let presentation {
            Button(title) {
                presentation.wrappedValue = PracticeSessionPresentation(destination: AnyView(destination()))
            }
        } else {
            NavigationLink(title, destination: destination)
        }
    }
}
