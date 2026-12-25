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
struct RecallScheduleView: View {
    let auth: AuthService
    let addSource: () -> Void
    @Environment(\.scenePhase) private var phase
    @Environment(\.layoutDirection) private var layoutDirection
    @State private var model: RecallScheduleModel
    init(auth: AuthService, addSource: @escaping () -> Void) {
        self.auth = auth
        self.addSource = addSource
        _model = State(initialValue: RecallScheduleModel(auth: auth))
    }
    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(model.date, format: .dateTime.month(.wide).year())
                        .font(RevioDesign.Typography.authTitle)
                        .accessibilityAddTraits(.isHeader)

                    Spacer()

                    NavigationLink("Recall overview") { RecallHomeView(auth: auth) }
                        .buttonStyle(.glass)

                    Button(action: addSource) {
                        Image(systemName: "plus")
                            .frame(minWidth: RevioDesign.Size.controlMinHeight,
                                   minHeight: RevioDesign.Size.controlMinHeight)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Add learning source")
                }

                ScheduleWeekdayStrip(days: weekDays, showsSkeleton: model.showsSkeleton)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 24).onEnded { value in
                            let swipe = value.translation
                            guard abs(swipe.width) > abs(swipe.height) else { return }
                            let direction = swipe.width < 0 ? 1 : -1
                            model.moveWeek(by: layoutDirection == .rightToLeft ? -direction : direction)
                        }
                    )
                    .accessibilityAction(named: Text("Previous week")) { model.moveWeek(by: -1) }
                    .accessibilityAction(named: Text("Next week")) { model.moveWeek(by: 1) }

                if let error = model.error {
                    Text(error).foregroundStyle(RevioDesign.Colors.error)
                    Button("Retry") { Task { await model.refresh() } }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)

            ScheduleCalendarCanvas(
                date: model.date,
                headerText: nextReviewText,
                showsFirstRecallCard: showsFirstRecallCard
            )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RevioDesign.Colors.background.ignoresSafeArea())
        .toolbarBackgroundVisibility(.hidden, for: .tabBar)
        .toolbar(.hidden, for: .navigationBar)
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

    private var weekDays: [ScheduleWeekdayStrip.Day] {
        let pendingCounts = Dictionary(uniqueKeysWithValues: model.days.map { ($0.date, $0.recall_count) })
        return model.weekDates.map { date in
            let day = RecallService.day(date)
            return ScheduleWeekdayStrip.Day(
                date: date,
                completedReviews: model.completedCountsByDay[day, default: 0],
                pendingReviews: pendingCounts[day, default: 0]
            )
        }
    }

    private var showsFirstRecallCard: Bool {
        !model.showsSkeleton && model.error == nil && model.nextReview == nil && model.completedCountsByDay.isEmpty
    }

    private var nextReviewText: Text? {
        if let review = model.nextReview {
            if review.next_review_at <= .now {
                return Text("Ready to review: \(review.concept_title)")
            }
            return Text("Next review: \(review.concept_title)\n\(review.next_review_at, format: .dateTime.month().day().hour().minute())")
        }
        if model.showsSkeleton || model.error != nil { return nil }
        return Text("No reviews scheduled")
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
                        PracticeSessionButton("Start due recall") { PracticeSessionView(auth: auth, launch: .recall(.concept(conceptID))) }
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
        PracticeSessionButton("Recall due concepts") { PracticeSessionView(auth: auth, launch: .recall(.subject(subjectID))) }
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
