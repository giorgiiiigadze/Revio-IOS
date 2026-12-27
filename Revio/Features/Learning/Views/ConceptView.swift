import SwiftUI

struct ConceptView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(ToastCenter.self) private var toasts: ToastCenter?
    let concept: Concept
    let model: LearnModel
    @State private var detail: Concept?
    @State private var error: String?
    @State private var confirmingDelete = false
    @State private var deleting = false
    @State private var deleteError: String?

    private var title: String { (detail ?? concept).title }

    var body: some View {
        List {
            if let deleteError {
                Text(deleteError).foregroundStyle(RevioDesign.Colors.error)
            }
            Text((detail ?? concept).explanation).textSelection(.enabled)
            PracticeSessionButton("Practice Concept") {
                PracticeSessionView(auth: model.service.auth, target: .concept(concept.id))
            }.disabled(deleting)
            ConceptRecallSection(conceptID: concept.id, auth: model.service.auth)
                .disabled(deleting)
            if let error { Text(error); Button("Retry") { Task { await load() } } }
        }
        .navigationTitle(title)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if deleting {
                    ProgressView().accessibilityLabel("Deleting concept")
                } else {
                    Menu {
                        Button("Delete concept", systemImage: "trash", role: .destructive) {
                            confirmingDelete = true
                        }
                    } label: {
                        Label("Concept options", systemImage: "ellipsis.circle")
                            .labelStyle(.iconOnly)
                    }
                }
            }
        }
        .alert("Delete concept?", isPresented: $confirmingDelete) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) { Task { await deleteConcept() } }
        } message: {
            Text("“\(title)” and its exercises will be permanently deleted. Upcoming reviews will be removed from your schedule. Past reviews will stay in your session history.")
        }
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        do { detail = try await model.service.get("concepts/\(concept.id)/"); error = nil }
        catch { self.error = learningError(error) }
    }

    private func deleteConcept() async {
        guard !deleting else { return }
        deleting = true
        deleteError = nil
        defer { deleting = false }
        do {
            try await model.deleteConcept(concept.id)
            toasts?.show(.conceptDeleted)
            dismiss()
        } catch let error as URLError where error.code == .timedOut {
            deleteError = "Deleting the concept timed out. Please try again."
        } catch {
            deleteError = learningError(error)
        }
    }
}
