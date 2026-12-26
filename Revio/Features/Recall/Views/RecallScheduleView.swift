import SwiftUI

/// Uses the same native list and page background as Learn.
struct RecallScheduleView: View {
    let auth: AuthService
    let addSource: () -> Void
    @Environment(\.scenePhase) private var phase
    @State private var model: RecallScheduleModel
    init(auth: AuthService, addSource: @escaping () -> Void) {
        self.auth = auth
        self.addSource = addSource
        _model = State(initialValue: RecallScheduleModel(auth: auth))
    }
    var body: some View {
        List {
            Section {
                DatePicker("Date", selection: $model.date, displayedComponents: .date)
                if model.isLoaded {
                    nextReviewRow
                } else if model.error == nil {
                    ProgressView("Loading schedule…")
                }
                if let error = model.error {
                    Text(error).foregroundStyle(RevioDesign.Colors.error)
                    Button("Retry") { Task { await model.refresh() } }
                }
            }

            if model.isLoaded {
                Section {
                    if model.scheduled.isEmpty {
                        Text("No reviews scheduled").foregroundStyle(.secondary)
                    }
                    ForEach(model.scheduled) { state in
                        RecallStateRow(state: state, auth: auth, eligible: state.next_review_at <= .now)
                    }
                } header: {
                    Text(model.date, format: .dateTime.weekday(.wide).month(.wide).day())
                }

                if !model.completed.isEmpty {
                    Section("Completed") {
                        ForEach(model.completed) { review in
                            LabeledContent(review.concept.concept_title) {
                                Text(review.completedAt, format: .dateTime.hour().minute())
                            }
                        }
                    }
                }

                weekSection
            }

            Section {
                NavigationLink("Recall overview") { RecallHomeView(auth: auth) }
            }
        }
        .scrollContentBackground(.hidden)
        .background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
        .navigationTitle("Schedule")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Add learning source", systemImage: "plus", action: addSource)
            }
        }
        .task(id: model.requestKey) { await model.refresh() }
        .task {
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(30)) } catch { return }
                if phase == .active { model.followToday(); await model.refresh() }
            }
        }
        .refreshable { await model.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: .revioLearningChanged)) { _ in Task { await model.refresh() } }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in Task { await model.refresh() } }
        .onChange(of: phase) { _, value in if value == .active { model.followToday(); Task { await model.refresh() } } }
    }

    @ViewBuilder private var nextReviewRow: some View {
        if let review = model.nextReview {
            LabeledContent("Next review", value: review.concept_title)
            LabeledContent("Time") {
                if review.next_review_at <= .now {
                    Text("Ready now")
                } else {
                    Text(review.next_review_at, format: .dateTime.month().day().hour().minute())
                }
            }
        } else {
            LabeledContent("Next review", value: "None")
        }
    }

    private var weekSection: some View {
        let dueCounts = Dictionary(model.days.map { ($0.date, $0.recall_count) }, uniquingKeysWith: +)
        return Section {
            ForEach(model.weekDates, id: \.self) { date in
                let day = RecallService.day(date)
                LabeledContent {
                    Text(reviewStatus(due: dueCounts[day, default: 0], completed: model.completedCountsByDay[day, default: 0]))
                } label: {
                    Text(date, format: .dateTime.weekday(.wide).day())
                }
            }
        } header: {
            if let start = model.weekDates.first {
                Text("Week of \(start, format: .dateTime.month(.wide).day())")
            }
        }
    }

    private func reviewStatus(due: Int, completed: Int) -> String {
        switch (due, completed) {
        case (0, 0): "No reviews"
        case (_, 0): "\(due) due"
        case (0, _): "\(completed) completed"
        default: "\(due) due, \(completed) completed"
        }
    }
}
