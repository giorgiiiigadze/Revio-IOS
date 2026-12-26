import SwiftUI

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
                if phase == .active { model.followToday(); await model.refresh() }
            }
        }
        .refreshable { await model.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: .revioLearningChanged)) { _ in Task { await model.refresh() } }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in Task { await model.refresh() } }
        .onChange(of: phase) { _, value in if value == .active { model.followToday(); Task { await model.refresh() } } }
    }

    private var weekDays: [ScheduleWeekdayStrip.Day] {
        let pendingCounts = Dictionary(model.days.map { ($0.date, $0.recall_count) }, uniquingKeysWith: +)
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
