import SwiftUI

/// Celebrates the first finished session of the day: the flame lights and Rev hops in
/// beside it, then today's circle fills and Rev catches fire too.
struct StreakRelitView: View {
    let week: StreakWeek
    let streak: SessionStreak
    let done: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isLit = false
    @State private var isTodayFilled = false
    @State private var showsButton = false
    @State private var pulse = 0

    var body: some View {
        GeometryReader { geometry in
            let flameHeight = min(272, geometry.size.height * 0.38)
            let revFlameHeight = flameHeight * 0.56
            let flameWidth = { (height: CGFloat) in IdleFlameFrame.size(height: height).width }
            // Enough to join them without covering the big flame's light center.
            let overlap = flameWidth(revFlameHeight) * 0.32

            VStack(spacing: 0) {
                Spacer(minLength: 0)

                AnimatedFlame(isLit: isLit, pulse: pulse, height: flameHeight)
                    .overlay(alignment: .bottom) {
                        // Their outlines share a colour, so the two flames join into one fire.
                        BurningRev(hasArrived: isLit, isTodayFilled: isTodayFilled, height: revFlameHeight)
                            .offset(x: overlap - (flameWidth(flameHeight) + flameWidth(revFlameHeight)) / 2)
                    }

                // Rolls up by one as today's circle fills.
                Text(headline)
                    .rollingText(value: isTodayFilled)
                    .font(RevioDesign.Typography.authTitle)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.top, geometry.size.height * 0.05)
                    .opacity(isLit ? 1 : 0)
                    .animation(.easeOut(duration: 0.3).delay(reduceMotion ? 0 : 0.35), value: isLit)
                    .accessibilityLabel("Your streak is now \(streak.current_streak) \(streak.current_streak == 1 ? "day" : "days").")
                    .accessibilityAddTraits(.isHeader)

                HStack(spacing: RevioDesign.Spacing.medium) {
                    ForEach(week.days) { day in
                        StreakDayCircle(day: day, isFilled: day.kind == .studied && (!day.isToday || isTodayFilled))
                    }
                }
                .padding(.top, RevioDesign.Spacing.xxLarge)
                .opacity(isLit ? 1 : 0)
                .animation(.easeOut(duration: 0.3).delay(reduceMotion ? 0 : 0.35), value: isLit)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("You studied on \(week.studiedCount) of 7 days this week.")

                Text(message)
                    .font(RevioDesign.Typography.authPrompt)
                    .foregroundStyle(RevioDesign.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, RevioDesign.Spacing.xxLarge)
                    .opacity(showsButton ? 1 : 0)
                    .animation(.easeOut(duration: 0.3), value: showsButton)

                Spacer(minLength: 0)

                Button("Continue", action: done)
                    .modifier(ExercisePrimaryActionStyle(font: RevioDesign.Typography.authAction))
                    .opacity(showsButton ? 1 : 0)
                    .animation(.easeOut(duration: 0.3), value: showsButton)
                    .disabled(!showsButton)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, RevioDesign.Spacing.page)
            .padding(.bottom, RevioDesign.Spacing.small)
        }
        .background(RevioDesign.Colors.exerciseSessionBackground.ignoresSafeArea())
        .sensoryFeedback(.success, trigger: isTodayFilled)
        .accessibilityAddTraits(.isModal)
        .task {
            do {
                try await Task.sleep(for: .milliseconds(150))
                isLit = true
                try await Task.sleep(for: .milliseconds(reduceMotion ? 200 : 1000))
                isTodayFilled = true
                pulse += 1
                try await Task.sleep(for: .milliseconds(reduceMotion ? 0 : 1000))
                showsButton = true
            } catch {
                // Leaving the page cancels the sequence.
            }
        }
    }

    private var headline: String {
        isTodayFilled ? "\(streak.current_streak)-day streak!" : "\(max(0, streak.current_streak - 1))-day streak"
    }

    private var message: String {
        // The headline already shows the number of days.
        if streak.milestone_reached != nil {
            return streak.freeze_earned ? "You hit a milestone and earned a streak freeze." : "You hit a milestone. Keep it going!"
        }
        return streak.news ?? "Come back tomorrow to keep it going."
    }
}

/// Fills with a bounce, draws its check, and sends out one ring.
private struct StreakDayCircle: View {
    let day: StreakWeek.Day
    let isFilled: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let isDark = colorScheme == .dark
        // Only today changes while the page is open.
        let moves = day.isToday && !reduceMotion

        VStack(spacing: RevioDesign.Spacing.small) {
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

                if day.kind == .frozen {
                    // Its icicles and flakes reach past the circle, which fills 100 of its 160 points.
                    Image("FrozenDay")
                        .resizable()
                        .scaledToFit()
                        .scaleEffect(1.6)
                }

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
        StreakRelitView(week: Self.sample, streak: Self.streak) { run += 1 }
            .id(run)
    }

    private static let streak = SessionStreak(current_streak: 7, extended: true, freezes_used: 0,
                                              freeze_earned: true, milestone_reached: 7)

    /// Monday frozen, then Tuesday to Thursday studied, with Thursday as today.
    private static let sample: StreakWeek = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        let monday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 7))!
        return StreakWeek(days: (0..<7).map { offset in
            StreakWeek.Day(date: calendar.date(byAdding: .day, value: offset, to: monday)!,
                             kind: offset == 0 ? .frozen : (1...3).contains(offset) ? .studied : nil, isToday: offset == 3)
        })
    }()
}
#endif
