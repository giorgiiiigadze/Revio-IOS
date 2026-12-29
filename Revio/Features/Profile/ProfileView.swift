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
    @State private var xpTotal: Int?

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    illustrationHeader(topInset: geometry.safeAreaInsets.top)

                    if !name.isEmpty || email != nil || joinedYear != nil {
                        profileDetails
                            .font(.custom("Sansation-Bold", size: 14, relativeTo: .subheadline))
                            .tracking(0.7)
                            .textCase(.uppercase)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 16)
                    }

                    if let xpTotal {
                        xpSection(total: xpTotal)
                            .padding(.horizontal, 21)
                    }

                    activitySection
                        .padding(.horizontal, 21)
                }
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 24)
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

    private func xpSection(total: Int) -> some View {
        let points = XP.inCurrentBrain(total: total)
        let remaining = XP.perBrain - points

        return HStack(spacing: 18) {
            BrainMeter(fill: Double(points) / Double(XP.perBrain), height: 72)

            VStack(alignment: .leading, spacing: 4) {
                Text("\(total) XP")
                    .font(RevioDesign.Typography.authTitle)
                    .foregroundStyle(RevioDesign.Colors.xpText)
                Text(remaining == 0 ? "Your brain is full!" : "\(remaining) XP to fill your brain")
                    .font(.subheadline)
                    .rollingText(value: remaining)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(18)
        .modifier(ExerciseCardBorder(cornerRadius: 28, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    private var activitySection: some View {
        VStack(spacing: 12) {
            FilterContainer(options: FilterPeriod.allCases, selection: $activityPeriod) { $0.title }
                .accessibilityLabel("Practice activity period")

            VStack(alignment: .leading, spacing: 8) {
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
            .padding(.horizontal, 18)
            .padding(.vertical, 20)
            .modifier(ExerciseCardBorder(cornerRadius: 28, lineWidth: 1))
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
        if let total = try? await PracticeService(auth: auth).xpTotal(), !Task.isCancelled {
            xpTotal = total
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
