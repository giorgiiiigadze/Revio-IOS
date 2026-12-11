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
                        NavigationLink("Start available recalls") { PracticeSessionView(auth: auth, launch: .recall(.all)) }
                    } else if summary.next_recall_at != nil && summary.due_today_count > 0 {
                        Text("Your next recalls are scheduled for later.")
                    } else if summary.hasHistory {
                        Text("You're caught up. Nice work!")
                    } else {
                        Text("Add study notes in Learn and complete your first practice session to start scheduling recalls.")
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
                        NavigationLink("Resume \(session.session_type) session") {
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
                NavigationLink("Recall this concept") { PracticeSessionView(auth: auth, launch: .recall(.concept(state.concept_id))) }
            } else { Text("Upcoming").foregroundStyle(.secondary) }
        }
    }
}
struct RecallScheduleView: View {
    let auth: AuthService
    @Environment(\.scenePhase) private var phase
    @State private var model: RecallScheduleModel
    init(auth: AuthService) { self.auth = auth; _model = State(initialValue: RecallScheduleModel(auth: auth)) }
    var body: some View {
        @Bindable var model = model
        List {
            Section("Calendar") {
                DatePicker("Selected date", selection: $model.date, displayedComponents: .date).datePickerStyle(.graphical)
                Picker("Subject", selection: $model.subject) {
                    Text("All subjects").tag(Optional<UUID>.none)
                    ForEach(model.subjects) { subject in Text(subject.title).tag(Optional(subject.id)) }
                }
            }
            if model.busy { ProgressView("Loading schedule…") }
            if let error = model.error { Text(error).foregroundStyle(RevioDesign.Colors.error); Button("Retry") { Task { await model.refresh() } } }
            Section(model.date.formatted(date: .complete, time: .omitted)) {
                if model.scheduled.isEmpty && !model.busy && model.error == nil { Text("No recalls scheduled for this date.") }
                ForEach(model.scheduled) { state in RecallStateRow(state: state, auth: auth, eligible: state.next_review_at <= .now) }
            }
            if !model.completed.isEmpty {
                Section("Completed on this date") {
                    ForEach(model.completed) { row in
                        VStack(alignment: .leading) {
                            Label(row.concept.concept_title, systemImage: "checkmark.circle")
                            Text(row.completedAt, format: .dateTime.hour().minute())
                        }
                    }
                }
            }
            Section("Daily workload this month") {
                ForEach(model.days) { day in
                    Button {
                        let parts = day.date.split(separator: "-").compactMap { Int($0) }
                        if parts.count == 3, let date = Calendar(identifier: .gregorian).date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) { model.date = date }
                    } label: { LabeledContent(day.date, value: "\(day.recall_count) recalls") }
                }
            }
        }
        .scrollContentBackground(.hidden).background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
        .navigationTitle("Schedule")
        .task(id: model.requestKey) { await model.refresh() }
        .task {
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(30)) } catch { return }
                if phase == .active { await model.refresh() }
            }
        }
        .refreshable { await model.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: .revioLearningChanged)) { _ in Task { await model.refresh() } }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in Task { await model.refresh() } }
        .onChange(of: phase) { _, value in if value == .active { Task { await model.refresh() } } }
    }
}
struct ConceptRecallSection: View {
    let conceptID: UUID
    let auth: AuthService
    @Environment(\.scenePhase) private var phase
    @State private var recall: ConceptRecall?
    @State private var history: [RecallReview] = []
    @State private var busy = false
    @State private var error: String?
    var body: some View {
        Section("Recall schedule") {
            if let recall {
                if let state = recall.recall_state {
                    if let last = state.last_reviewed_at { Text("Last reviewed: \(last.formatted(date: .abbreviated, time: .shortened))") }
                    Text("Next recall: \(state.next_review_at.formatted(date: .abbreviated, time: .shortened))")
                    if state.next_review_at <= .now {
                        NavigationLink("Start due recall") { PracticeSessionView(auth: auth, launch: .recall(.concept(conceptID))) }
                    } else { Text("Scheduled for later") }
                } else { Text("No recall schedule yet. Complete practice with an answer to start scheduling recalls.") }
            }
            if busy { ProgressView("Loading recall information…") }
            if let error { Text(error); Button("Retry recall information") { Task { await load() } } }
        }
        if !history.isEmpty {
            Section("Previous reviews") {
                ForEach(history) { review in
                    VStack(alignment: .leading) {
                        Text(review.reviewed_at, format: .dateTime.month().day().year().hour().minute())
                        Text("Recall rating: \(review.rating.capitalized)").font(.subheadline)
                    }
                }
            }
        }
        Section {}.task { await load() }
            .onReceive(NotificationCenter.default.publisher(for: .revioLearningChanged)) { _ in Task { await load() } }
            .onChange(of: phase) { _, value in if value == .active { Task { await load() } } }
            .task {
                while !Task.isCancelled {
                    do { try await Task.sleep(for: .seconds(30)) } catch { return }
                    if phase == .active { await load() }
                }
            }
    }
    private func load() async {
        guard !busy, auth.hasSession else { return }
        busy = true; error = nil
        defer { busy = false }
        do {
            let service = RecallService(auth: auth)
            async let recall = service.concept(conceptID)
            async let history = service.history(conceptID)
            let values = try await (recall, history)
            guard auth.hasSession, !Task.isCancelled else { return }
            self.recall = values.0; self.history = values.1
        } catch { if !Task.isCancelled && auth.hasSession { self.error = learningError(error) } }
    }
}

struct SubjectRecallAction: View {
    let subjectID: UUID
    let auth: AuthService
    @State private var available = 0
    var body: some View {
        NavigationLink("Recall due concepts") { PracticeSessionView(auth: auth, launch: .recall(.subject(subjectID))) }
            .disabled(available == 0)
            .task { await refresh() }
            .onReceive(NotificationCenter.default.publisher(for: .revioLearningChanged)) { _ in Task { await refresh() } }
            .task {
                while !Task.isCancelled {
                    do { try await Task.sleep(for: .seconds(30)) } catch { return }
                    await refresh()
                }
            }
    }
    private func refresh() async {
        do {
            let value = try await RecallService(auth: auth).summary(subject: subjectID)
            if auth.hasSession && !Task.isCancelled { available = value.available_now_count }
        } catch { available = 0 }
    }
}
