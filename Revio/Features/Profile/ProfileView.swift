import SwiftUI

struct ProfileView<Account: View>: View {
    let name: String
    var email: String? = nil
    var joinedYear: String? = nil
    var auth: AuthService? = nil
    @ViewBuilder let account: () -> Account

    @State private var activityPeriod: FilterPeriod = .week
    @State private var completedDates: [Date]?
    @State private var activityLoadFailed = false
    @State private var progress: LearnerProgress?

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(alignment: .leading, spacing: RevioDesign.Spacing.xLarge) {
                    illustrationHeader(topInset: geometry.safeAreaInsets.top)

                    if !name.isEmpty || email != nil || joinedYear != nil {
                        profileDetails
                            .font(.custom("Sansation-Bold", size: 14, relativeTo: .subheadline))
                            .tracking(0.7)
                            .textCase(.uppercase)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, RevioDesign.Spacing.page)
                    }

                    if let progress {
                        levelSection(progress)
                            .padding(.horizontal, RevioDesign.Spacing.page)
                    }

                    activitySection
                        .padding(.horizontal, RevioDesign.Spacing.page)
                }
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
                .padding(.bottom, RevioDesign.Spacing.xxLarge)
            }
            .task { await loadActivity() }
            .refreshable { await loadActivity() }
            .scrollBounceBehavior(.always, axes: .vertical)
            .scrollEdgeEffectHidden(true, for: .top)
            .ignoresSafeArea(edges: .top)
        }
        .background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Group {
                    if !name.isEmpty {
                        Text(name).textCase(.uppercase)
                    } else if let email {
                        Text(email).lineLimit(1)
                    } else {
                        Text("Profile")
                    }
                }
                .font(.headline.weight(.heavy))
                .foregroundStyle(.black)
                .accessibilityAddTraits(.isHeader)
            }

            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(destination: account) {
                    Image(systemName: "gearshape")
                        .foregroundStyle(.black)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Account settings")
            }
            .sharedBackgroundVisibility(.hidden)
        }
        .toolbarBackground(.white, for: .navigationBar)
        .toolbarBackgroundVisibility(.visible, for: .navigationBar)
        .toolbarColorScheme(.light, for: .navigationBar)
        .toolbarBackgroundVisibility(.hidden, for: .tabBar)
    }

    private func levelSection(_ progress: LearnerProgress) -> some View {
        let level = progress.level

        return HStack(spacing: RevioDesign.Spacing.large) {
            BrainMeter(fill: level.fraction, height: 72)

            VStack(alignment: .leading, spacing: RevioDesign.Spacing.xSmall) {
                Text("Level \(level.number)")
                    .font(RevioDesign.Typography.authTitle)
                    .foregroundStyle(RevioDesign.Colors.xpText)
                Text("\(progress.xp_total) XP · \(level.remaining) more to level \(level.number + 1)")
                    .font(.subheadline)
                    .rollingText(value: progress.xp_total)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(RevioDesign.Spacing.large)
        .modifier(ExerciseCardBorder(cornerRadius: RevioDesign.Radius.card, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    private var activitySection: some View {
        VStack(spacing: RevioDesign.Spacing.medium) {
            FilterContainer(options: FilterPeriod.allCases, selection: $activityPeriod) { $0.title }
                .accessibilityLabel("Practice activity period")

            VStack(alignment: .leading, spacing: RevioDesign.Spacing.small) {
                Text("Completed sessions")
                    .font(RevioDesign.Typography.sectionTitle)
                    .accessibilityAddTraits(.isHeader)

                if let completedDates {
                    let now = Date.now
                    let start = Calendar.current.date(byAdding: activityPeriod.calendarComponent, value: -1, to: now) ?? now
                    let count = completedDates.count { $0 >= start && $0 <= now }
                    Text(count, format: .number)
                        .font(RevioDesign.Typography.authTitle)
                        .rollingText(value: count)
                    if activityLoadFailed {
                        Text("Couldn’t refresh practice activity.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                } else if activityLoadFailed {
                    Text("Couldn’t load practice activity.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    ProgressView("Loading practice activity…")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, RevioDesign.Spacing.large)
            .padding(.vertical, RevioDesign.Spacing.xLarge)
            .modifier(ExerciseCardBorder(cornerRadius: RevioDesign.Radius.card, lineWidth: 1))
        }
    }

    private func loadActivity() async {
        guard let auth else {
            completedDates = []
            return
        }
        do {
            let sessions = try await RecallService(auth: auth).completedSessions()
            guard !Task.isCancelled else { return }
            completedDates = sessions.map(\.results.completed_at)
            activityLoadFailed = false
        } catch {
            guard !Task.isCancelled else { return }
            activityLoadFailed = true
        }
        // XP is extra here: a failure leaves the last total, or no card.
        if let latest = try? await PracticeService(auth: auth).progress(), !Task.isCancelled {
            progress = latest
        }
    }

    private func illustrationHeader(topInset: CGFloat) -> some View {
        Color.clear
            .frame(height: 248)
            .accessibilityHidden(true)
            .padding(.top, topInset)
            .background {
                GeometryReader { geometry in
                    let pullDistance = max(0, geometry.frame(in: .scrollView(axis: .vertical)).minY)

                    Color.white
                        .frame(height: geometry.size.height + pullDistance)
                        .offset(y: -pullDistance)
                }
            }
    }

    private var profileDetails: Text {
        let identity = name.isEmpty ? email : "@\(name)"
        if let identity, let joinedYear {
            return Text("\(identity) · Joined \(joinedYear)")
        }
        if let joinedYear {
            return Text("Joined \(joinedYear)")
        }
        return Text(identity ?? "")
    }
}

#Preview("Profile — Dark") {
    NavigationStack {
        ProfileView(name: "Giorgi Giorgadze", joinedYear: "2026") {
            Form {
                Section("Account") { Text("Account settings") }
            }
            .navigationTitle("Account")
        }
    }
    .preferredColorScheme(.dark)
}
