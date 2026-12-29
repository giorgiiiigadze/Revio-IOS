import SwiftUI

/// A button title that turns into a spinner, in the same space, only when the wait is long enough to notice.
struct BusyLabel: View {
    let title: LocalizedStringKey
    let isBusy: Bool
    var busyDescription: LocalizedStringKey = "Loading"
    var tint: Color = .primary

    @State private var showsSpinner = false

    var body: some View {
        Text(title)
            .rollingText(value: title)
            .opacity(showsSpinner ? 0 : 1)
            .overlay {
                if showsSpinner { ProgressView().tint(tint) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(showsSpinner ? busyDescription : title)
            .task(id: isBusy) {
                showsSpinner = false
                guard isBusy else { return }
                try? await Task.sleep(for: .milliseconds(400))
                if !Task.isCancelled { showsSpinner = true }
            }
    }
}

#if DEBUG
#Preview("Busy Button") {
    @Previewable @State var isBusy = false

    Button { isBusy.toggle() } label: {
        BusyLabel(title: "Check", isBusy: isBusy, tint: .black)
    }
    .buttonStyle(RevioPrimaryButtonStyle(font: RevioDesign.Typography.authAction))
    .padding()
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(RevioDesign.Colors.exerciseSessionBackground)
    .preferredColorScheme(.dark)
}
#endif
