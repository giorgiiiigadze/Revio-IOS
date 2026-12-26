import SwiftUI

/// Uses the same native list and shared brand surface as Learn and Library.
struct RecallHomeView: View {
    let auth: AuthService
    @Environment(\.scenePhase) private var phase
    @State private var model: RecallDashboardModel
    init(auth: AuthService) { self.auth = auth; _model = State(initialValue: RecallDashboardModel(auth: auth)) }
    var body: some View {
        List {
            Section("Your recalls") {
                if let summary = model.summary {
                    if summary.available_now_count > 0 {
                        Text("\(summary.available_now_count) concepts available now").font(.headline)
                        PracticeSessionButton("Start available recalls") { PracticeSessionView(auth: auth, launch: .recall(.all)) }
                    } else if summary.next_recall_at != nil && summary.due_today_count > 0 {
                        Text("Your next recalls are scheduled for later.")
                    } else if summary.hasHistory {
                        Text("You're caught up. Nice work!")
                    } else {
                        Text("Add study material and complete your first practice session to start scheduling recalls.")
                    }
                    LabeledContent("Scheduled today", value: "\(summary.due_today_count)")
                    LabeledContent("Overdue", value: "\(summary.overdue_count)")
                    LabeledContent("Completed today", value: "\(summary.completed_today_count)")
                    LabeledContent("Upcoming after today", value: "\(summary.upcoming_count)")
                    if let next = summary.next_recall_at { Text("Next recall: \(next.formatted(date: .abbreviated, time: .shortened))") }
                }
                if model.busy { ProgressView("Refreshing recalls…") }
                if let error = model.error { Text(error).foregroundStyle(RevioDesign.Colors.error); Button("Retry") { Task { await model.refresh() } } }
            }
            if !model.due.isEmpty {
                Section("Available concepts") { ForEach(model.due) { state in RecallStateRow(state: state, auth: auth, eligible: true) } }
            }
            if !model.upcoming.isEmpty {
                Section("Upcoming") { ForEach(model.upcoming) { state in RecallStateRow(state: state, auth: auth, eligible: false) } }
            }
            if !model.sessions.isEmpty {
                Section("Continue a saved session") {
                    ForEach(model.sessions) { session in
                        PracticeSessionButton("Resume \(session.session_type) session") {
                            ExerciseCountdownView {
                                PracticeSessionView(auth: auth, launch: .resume(session.id))
                            }
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden).background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
        .navigationTitle("Recall overview")
        .refreshable { await model.refresh() }
        .task { await model.refresh() }
        .task {
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(30)) } catch { return }
                if phase == .active { await model.refresh() }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .revioLearningChanged)) { _ in Task { await model.refresh() } }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in Task { await model.refresh() } }
        .onChange(of: phase) { _, value in if value == .active { Task { await model.refresh() } } }
    }
}
struct RecallStateRow: View {
    let state: RecallState
    let auth: AuthService
    let eligible: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: RevioDesign.Spacing.small) {
            Text(state.concept_title).font(.headline)
            Text(state.subject.title).font(.subheadline).foregroundStyle(.secondary)
            Text(state.next_review_at, format: .dateTime.month().day().hour().minute())
            if eligible {
                Text(Calendar.current.startOfDay(for: .now) > state.next_review_at ? "Overdue" : "Due now").foregroundStyle(RevioDesign.Colors.warning)
                PracticeSessionButton("Recall this concept") { PracticeSessionView(auth: auth, launch: .recall(.concept(state.concept_id))) }
            } else { Text("Upcoming").foregroundStyle(.secondary) }
        }
    }
}
