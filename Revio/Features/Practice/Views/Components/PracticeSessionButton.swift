import SwiftUI

struct PracticeSessionPresentation: Identifiable {
    let id = UUID()
    let destination: AnyView
}

extension EnvironmentValues {
    @Entry var practiceSessionPresentation: Binding<PracticeSessionPresentation?>? = nil
    /// True while a session, or a page that can start one, is on top of the page showing progress.
    @Entry var coversPracticeProgress = false
}

/// Keeps the full-screen session above the tab view, even if its launching row changes.
struct PracticeSessionHost: ViewModifier {
    @State private var presentation: PracticeSessionPresentation?
    var onDismiss: () -> Void = {}

    func body(content: Content) -> some View {
        content
            .environment(\.practiceSessionPresentation, $presentation)
            .environment(\.coversPracticeProgress, presentation != nil)
            .fullScreenCover(item: $presentation, onDismiss: onDismiss) { presentation in
                presentation.destination
                    .interactiveDismissDisabled()
            }
    }
}

struct PracticeSessionButton<Destination: View>: View {
    let title: LocalizedStringKey
    let rollsTitle: Bool
    @ViewBuilder let destination: () -> Destination

    @Environment(\.practiceSessionPresentation) private var presentation

    init(_ title: LocalizedStringKey, rollsTitle: Bool = true,
         @ViewBuilder destination: @escaping () -> Destination) {
        self.title = title
        self.rollsTitle = rollsTitle
        self.destination = destination
    }

    var body: some View {
        if let presentation {
            Button {
                presentation.wrappedValue = PracticeSessionPresentation(destination: AnyView(destination()))
            } label: {
                label
            }
        } else {
            NavigationLink(destination: destination) { label }
        }
    }

    @ViewBuilder private var label: some View {
        if rollsTitle {
            Text(title).rollingText(value: title)
        } else {
            Text(title)
        }
    }
}
