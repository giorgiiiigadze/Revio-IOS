import SwiftUI

struct SectionPageView: View {
    let model: ExerciseHomeModel
    let palette: RevioBadgePalette
    private let openedSection: HomeSection

    @Environment(\.dismiss) private var dismiss
    @State private var selectedID: UUID?

    init(model: ExerciseHomeModel, section: HomeSection, palette: RevioBadgePalette) {
        self.model = model
        self.palette = palette
        openedSection = section
    }

    var body: some View {
        // Read the live section so progress updates after a session.
        let section = model.sections.first { $0.id == openedSection.id } ?? openedSection
        let currentID = model.currentConceptID(in: section)
        let shownConcept = section.concepts.first { $0.id == selectedID }
            ?? section.concepts.first { $0.id == currentID }
            ?? section.concepts.first

        NavigationStack {
            content(section: section, currentID: currentID, shownConcept: shownConcept)
                .background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
                .navigationTitle(section.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { toolbar(section: section) }
        }
        // Home's session host is covered by this page, so sessions open from here.
        .modifier(PracticeSessionHost(onDismiss: refreshAfterSession))
    }

    private func content(section: HomeSection, currentID: UUID?, shownConcept: HomeConcept?) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    if model.loaded, model.error != nil {
                        HomeRefreshNotice(model: model)
                            .padding([.horizontal, .top], 21)
                    }

                    SectionLevelPath(section: section, palette: palette, currentID: currentID, selectedID: selectedID) { id in
                        selectedID = id
                    }
                    // Room for Rev above the first level.
                    .padding(.top, 72)
                    .padding(.bottom, RevioDesign.Spacing.section)
                }
            }
            .scrollIndicators(.hidden)
            // Taller than the Library's so it shows above the card.
            .overlay { BottomGlow(color: palette.dark, height: 360) }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let shownConcept {
                    card(for: shownConcept)
                }
            }
            .task {
                guard selectedID == nil, let shownConcept else { return }
                proxy.scrollTo(shownConcept.id, anchor: .center)
                // Let the page finish opening so Rev's entrance is visible.
                try? await Task.sleep(for: .milliseconds(450))
                if !Task.isCancelled, selectedID == nil { selectedID = shownConcept.id }
            }
        }
    }

    private func card(for concept: HomeConcept) -> some View {
        let action = model.action(for: concept)

        return SectionLevelCard(concept: concept, action: action, palette: palette) {
            if let auth = model.auth {
                PracticeSessionView(auth: auth, launch: launch(action, concept: concept))
            } else {
                Text(concept.title)
                    .padding()
            }
        }
        .padding(.horizontal, 21)
        .padding(.bottom, 16)
    }

    @ToolbarContentBuilder
    private func toolbar(section: HomeSection) -> some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button("Close section", systemImage: "chevron.down") {
                dismiss()
            }
        }

        ToolbarItem(placement: .principal) {
            Text(section.title)
                .font(RevioDesign.Typography.pageTitle)
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
        }

        ToolbarItem(placement: .topBarTrailing) {
            SectionProgressRing(completed: section.completedCount, total: section.concepts.count, color: palette.base)
        }
        .sharedBackgroundVisibility(.hidden)
    }

    private func launch(_ action: ConceptAction, concept: HomeConcept) -> SessionLaunch {
        switch action {
        case let .resume(sessionID, _): .resume(sessionID)
        case .review: .recall(.concept(concept.id))
        case .start, .practiceAgain: .practice(.concept(concept.id))
        }
    }

    private func refreshAfterSession() {
        Task {
            await model.refreshAll()
            moveOnIfFinished()
        }
    }

    /// Sends Rev to the next concept once the selected one has nothing left to do.
    private func moveOnIfFinished() {
        guard let section = model.sections.first(where: { $0.id == openedSection.id }),
              let concept = section.concepts.first(where: { $0.id == selectedID }),
              model.action(for: concept) == .practiceAgain,
              let nextID = model.currentConceptID(in: section) else { return }
        selectedID = nextID
    }
}

#if DEBUG
#Preview("Section Page — Dark") {
    SectionPagePreview(completed: 3)
        .preferredColorScheme(.dark)
}

#Preview("Section Page — New Section") {
    SectionPagePreview(completed: 0)
        .preferredColorScheme(.dark)
}

#Preview("Section Page — Light") {
    SectionPagePreview(completed: 3)
        .preferredColorScheme(.light)
}

private struct SectionPagePreview: View {
    @State private var model: ExerciseHomeModel

    init(completed: Int) {
        let samples = sectionPreviewExercises
        _model = State(initialValue: ExerciseHomeModel(
            samples: samples,
            completedExerciseIDs: Set(samples.prefix(completed).map(\.id))
        ))
    }

    var body: some View {
        if let section = model.sections.first {
            SectionPageView(model: model, section: section, palette: .blue)
        }
    }
}
#endif
