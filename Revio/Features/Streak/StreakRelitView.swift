import SwiftUI

/// Celebrates the first finished session of the day: the flame lights, then today's circle fills.
struct StreakRelitView: View {
    let week: PracticeWeek
    let done: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isLit = false
    @State private var isTodayFilled = false
    @State private var showsButton = false
    @State private var pulse = 0

    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 0) {
                Spacer(minLength: 0)

                AnimatedFlame(isLit: isLit, pulse: pulse, height: min(272, geometry.size.height * 0.38))

                HStack(spacing: 12) {
                    ForEach(week.days) { day in
                        StreakDayCircle(day: day, isFilled: day.isPracticed && (!day.isToday || isTodayFilled))
                    }
                }
                .padding(.top, geometry.size.height * 0.1)
                .opacity(isLit ? 1 : 0)
                .animation(.easeOut(duration: 0.3).delay(reduceMotion ? 0 : 0.35), value: isLit)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Your streak is lit for today. You practiced on \(week.practicedCount) of 7 days this week.")

                Spacer(minLength: 0)

                Button("Continue", action: done)
                    .modifier(ExercisePrimaryActionStyle(font: RevioDesign.Typography.authAction))
                    .opacity(showsButton ? 1 : 0)
                    .animation(.easeOut(duration: 0.3), value: showsButton)
                    .disabled(!showsButton)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 20)
            .padding(.bottom, RevioDesign.Spacing.small)
        }
        .background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
        .sensoryFeedback(.success, trigger: isTodayFilled)
        .accessibilityAddTraits(.isModal)
        .task {
            do {
                try await Task.sleep(for: .milliseconds(150))
                isLit = true
                try await Task.sleep(for: .milliseconds(reduceMotion ? 200 : 1000))
                isTodayFilled = true
                pulse += 1
                try await Task.sleep(for: .milliseconds(reduceMotion ? 0 : 700))
                showsButton = true
            } catch {
                // Leaving the page cancels the sequence.
            }
        }
    }
}

/// Fills with a bounce, draws its check, and sends out one ring.
private struct StreakDayCircle: View {
    let day: PracticeWeek.Day
    let isFilled: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let isDark = colorScheme == .dark
        // Only today changes while the page is open.
        let moves = day.isToday && !reduceMotion

        VStack(spacing: 8) {
            Text(day.date, format: .dateTime.weekday(.short))
                .font(.custom("Sansation-Bold", size: 15, relativeTo: .subheadline))
                .foregroundStyle(isFilled ? RevioDesign.Colors.streak : Color(white: isDark ? 0.38 : 0.6))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .animation(moves ? .easeOut(duration: 0.25) : nil, value: isFilled)

            ZStack {
                Circle()
                    .fill(Color(white: isDark ? 0.2 : 0.9))

                if moves && isFilled {
                    StreakRing()
                }

                Circle()
                    .fill(RevioDesign.Colors.streak)
                    .scaleEffect(isFilled ? 1 : 0.01)
                    .opacity(isFilled ? 1 : 0)
                    .animation(moves ? .spring(duration: 0.5, bounce: 0.5) : nil, value: isFilled)

                CheckShape()
                    .trim(from: 0, to: isFilled ? 1 : 0)
                    .stroke(Color(white: 0.11), style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round))
                    .opacity(isFilled ? 1 : 0)
                    .animation(moves ? .easeOut(duration: 0.25).delay(0.2) : nil, value: isFilled)
            }
            .aspectRatio(1, contentMode: .fit)
        }
        .frame(maxWidth: 38)
    }
}

private struct StreakRing: View {
    @State private var isExpanded = false

    var body: some View {
        Circle()
            .stroke(RevioDesign.Colors.streak, lineWidth: isExpanded ? 1 : 4)
            .scaleEffect(isExpanded ? 1.7 : 0.9)
            .opacity(isExpanded ? 0 : 1)
            .onAppear {
                withAnimation(.easeOut(duration: 0.6).delay(0.1)) { isExpanded = true }
            }
    }
}

private struct CheckShape: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX + rect.width * 0.32, y: rect.minY + rect.height * 0.53))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.45, y: rect.minY + rect.height * 0.66))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.69, y: rect.minY + rect.height * 0.38))
        }
    }
}

#if DEBUG
#Preview("Streak Relit — Dark") {
    StreakRelitPreview().preferredColorScheme(.dark)
}

#Preview("Streak Relit — Light") {
    StreakRelitPreview().preferredColorScheme(.light)
}

private struct StreakRelitPreview: View {
    @State private var run = 0

    var body: some View {
        StreakRelitView(week: Self.sample) { run += 1 }
            .id(run)
    }

    /// Tuesday to Thursday practiced, with Thursday as today.
    private static let sample: PracticeWeek = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        let monday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 7))!
        return PracticeWeek(days: (0..<7).map { offset in
            PracticeWeek.Day(date: calendar.date(byAdding: .day, value: offset, to: monday)!,
                             isPracticed: (1...3).contains(offset), isToday: offset == 3)
        })
    }()
}
#endif
