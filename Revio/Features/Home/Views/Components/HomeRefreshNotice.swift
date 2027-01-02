import SwiftUI

struct HomeRefreshNotice: View {
    let model: ExerciseHomeModel

    var body: some View {
        HStack(spacing: RevioDesign.Spacing.small) {
            Label(model.refreshErrorTitle, systemImage: "exclamationmark.circle")
                .font(.footnote)
                .foregroundStyle(.secondary)

            Spacer()

            Button("Retry") { Task { await model.refreshAll(restartCatalog: true) } }
                .font(.footnote.weight(.semibold))
                .disabled(model.loading)
        }
        .padding(RevioDesign.Spacing.medium)
        .background(RevioDesign.Colors.surface, in: RoundedRectangle(cornerRadius: RevioDesign.Radius.medium))
    }
}
