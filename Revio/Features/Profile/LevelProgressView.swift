import SwiftUI

/// A plain list of the learner's XP and level, straight from the backend.
struct LevelProgressView: View {
    let auth: AuthService

    @State private var progress: LearnerProgress?
    @State private var loadFailed = false

    var body: some View {
        List {
            if let progress {
                Section("Level") {
                    let level = progress.level
                    LabeledContent("Level", value: "\(level.number)")
                    LabeledContent("XP in this level", value: "\(level.xp_into_level) / \(level.level_cost)")
                    LabeledContent("XP to level \(level.number + 1)", value: "\(level.remaining)")
                    ProgressView(value: level.fraction)
                        .accessibilityLabel("Progress to the next level")
                }
                Section("XP") {
                    LabeledContent("Total XP", value: "\(progress.xp_total)")
                }
            } else if !loadFailed {
                ProgressView()
            }
            if loadFailed {
                Text("Couldn’t load your progress. Pull down to try again.")
            }
        }
        .navigationTitle("Progress and levels")
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        do {
            let loaded = try await PracticeService(auth: auth).progress()
            guard !Task.isCancelled else { return }
            progress = loaded
            loadFailed = false
        } catch {
            guard !Task.isCancelled else { return }
            loadFailed = true
        }
    }
}

#if DEBUG
#Preview("Progress and Levels") {
    NavigationStack {
        LevelProgressView(auth: AuthService { _, _, _ in
            Data(#"{"xp_total":27,"level":{"number":3,"xp_into_level":2,"level_cost":20}}"#.utf8)
        })
    }
}
#endif
