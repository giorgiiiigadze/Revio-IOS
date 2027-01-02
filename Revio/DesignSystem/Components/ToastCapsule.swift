import SwiftUI

struct ToastCapsule: View {
    let toast: Toast
    let perform: (ToastAction) -> Void
    let close: () -> Void

    var body: some View {
        HStack(spacing: RevioDesign.Spacing.small) {
            HStack(spacing: RevioDesign.Spacing.small) {
                icon
                    .accessibilityHidden(true)
                Text(toast.title)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(2)
            }
            .padding(.vertical, RevioDesign.Spacing.small)
            .accessibilityElement(children: .combine)

            if let button = toast.button {
                Button { perform(button.action) } label: {
                    Text(button.title)
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, RevioDesign.Spacing.medium)
                        .frame(minHeight: 32)
                        .background(foreground.opacity(0.16), in: Capsule())
                        // Looks smaller than the area that responds to a tap.
                        .frame(minHeight: RevioDesign.Size.controlMinHeight)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .fixedSize()
            } else if toast.staysUntilDismissed {
                Button(action: close) {
                    Image(systemName: "xmark")
                        .font(.footnote.weight(.bold))
                        .frame(width: RevioDesign.Size.controlMinHeight, height: RevioDesign.Size.controlMinHeight)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close")
            }
        }
        .foregroundStyle(foreground)
        .padding(.leading, RevioDesign.Spacing.large)
        .padding(.trailing, trailingPadding)
        .frame(minHeight: RevioDesign.Size.controlMinHeight)
        // Not interactive: only the button inside responds to touch.
        .glassEffect(glass, in: Capsule())
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape, close)
    }

    @ViewBuilder private var icon: some View {
        switch toast.icon {
        case .symbol(let name):
            Image(systemName: name)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(toast.kind == .success ? RevioDesign.Colors.correctAnswerEdge : foreground)
        case .brain:
            Image("Brain")
                .resizable()
                .scaledToFit()
                .frame(height: 20)
        }
    }

    private var trailingPadding: CGFloat {
        if toast.button != nil { return 6 }
        // The X already has space around it.
        return toast.staysUntilDismissed ? 0 : 14
    }

    private var glass: Glass {
        switch toast.kind {
        case .problem: .regular.tint(RevioDesign.Colors.incorrectAnswerFill)
        case .success, .info: .regular
        }
    }

    private var foreground: Color {
        switch toast.kind {
        case .problem: .white
        case .success, .info: .primary
        }
    }
}

/// Shows the current toast at the bottom of a page. Swiping down closes it.
struct ToastHost: ViewModifier {
    let center: ToastCenter
    /// False while something covers this page, so its toasts wait instead of passing unseen.
    var isActive = true
    /// Clears the tab bar on pages that have one.
    var bottomPadding: CGFloat = RevioDesign.Spacing.medium
    let perform: (ToastAction, Binding<PracticeSessionPresentation?>?) -> Void

    @Environment(\.practiceSessionPresentation) private var session
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @Environment(\.scenePhase) private var scenePhase
    @State private var dragOffset: CGFloat = 0

    private var visibleToast: Toast? {
        isActive && !center.isCovered && session?.wrappedValue == nil ? center.current : nil
    }

    func body(content: Content) -> some View {
        let toast = visibleToast

        content
            .overlay(alignment: .bottom) {
                ZStack(alignment: .bottom) {
                    if let toast {
                        ToastCapsule(toast: toast) { action in
                            center.dismiss(toast.id)
                            perform(action, session)
                        } close: {
                            center.dismiss(toast.id)
                        }
                        .offset(y: dragOffset)
                        .gesture(swipe(toast))
                        .id(toast.id)
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .padding(.horizontal, RevioDesign.Spacing.large)
                .padding(.bottom, bottomPadding)
                .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.4, bounce: 0.25), value: toast?.id)
            }
            .sensoryFeedback(trigger: toast?.id) { _, id in
                guard id != nil else { return nil }
                switch toast?.kind {
                case .success: return .success
                case .problem: return .error
                default: return nil
                }
            }
            .task(id: Timer(toast: toast?.id, isRunning: scenePhase != .background)) {
                dragOffset = 0
                guard let toast, scenePhase != .background else { return }
                AccessibilityNotification.Announcement(toast.title).post()
                guard !toast.staysUntilDismissed else { return }
                // VoiceOver needs time to reach the button.
                do { try await Task.sleep(for: .seconds(voiceOverEnabled ? 10 : 4)) } catch { return }
                center.dismiss(toast.id)
            }
    }

    private struct Timer: Equatable {
        let toast: Toast.ID?
        let isRunning: Bool
    }

    private func swipe(_ toast: Toast) -> some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { dragOffset = max(0, $0.translation.height) }
            .onEnded { value in
                if value.translation.height > 24 || value.predictedEndTranslation.height > 80 {
                    center.dismiss(toast.id)
                } else {
                    withAnimation(.spring(duration: 0.3)) { dragOffset = 0 }
                }
            }
    }
}

#if DEBUG
#Preview("1 Concepts ready") { ToastPreview(.conceptsReady(8)) }
#Preview("2 More exercises") { ToastPreview(.exercisesReady) }
#Preview("3 Level reached") { ToastPreview(.levelReached(3)) }
#Preview("4 Concept deleted") { ToastPreview(.conceptDeleted) }
#Preview("5 Review due") { ToastPreview(.reviewsDue(Array(previewDueConcepts.prefix(1)))!) }
#Preview("6 Several reviews due") { ToastPreview(.reviewsDue(previewDueConcepts)!) }
#Preview("7 Offline") { ToastPreview(.offline) }
#Preview("8 Refresh failed") { ToastPreview(.refreshFailed("Couldn’t update reviews")) }
#Preview("9 Notes failed") { ToastPreview(.notesFailed) }

#Preview("All — Dark") { ToastGallery().preferredColorScheme(.dark) }
#Preview("All — Light") { ToastGallery().preferredColorScheme(.light) }

private let previewDueConcepts = [
    DueConcept(id: UUID(), title: "Pooling Layers"),
    DueConcept(id: UUID(), title: "Activation Functions"),
    DueConcept(id: UUID(), title: "Backpropagation")
]

/// Behaves as in the app: it slides in, leaves or stays, and can be swiped away.
private struct ToastPreview: View {
    let toast: Toast
    @State private var center = ToastCenter()
    @State private var isDark = true
    @State private var lastAction = "None"

    init(_ toast: Toast) { self.toast = toast }

    var body: some View {
        TabView {
            ScrollView {
                VStack(spacing: RevioDesign.Spacing.xxLarge) {
                    Button("Show toast") { center.show(toast) }
                        .buttonStyle(.borderedProminent)
                    Toggle("Dark mode", isOn: $isDark)
                        .fixedSize()
                    LabeledContent("Button tapped", value: lastAction)
                        .fixedSize()
                    ToastPreviewContent()
                }
                .frame(maxWidth: .infinity)
                .padding()
            }
            .background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
            .tabItem { Label("Home", systemImage: "house") }
            Color.clear.tabItem { Label("Schedule", systemImage: "calendar") }
            Color.clear.tabItem { Label("Library", systemImage: "books.vertical") }
            Color.clear.tabItem { Label("Profile", systemImage: "person.crop.circle") }
        }
        .modifier(ToastHost(center: center, bottomPadding: ToastHost.aboveTabBar) { _, _ in
            lastAction = toast.button?.title ?? "None"
        })
        .preferredColorScheme(isDark ? .dark : .light)
        .onAppear { center.show(toast) }
    }
}

/// Colorful cards to scroll behind the glass, to check that the text stays readable.
private struct ToastPreviewContent: View {
    var body: some View {
        VStack(spacing: RevioDesign.Spacing.large) {
            ForEach(0..<12, id: \.self) { index in
                let palette = RevioBadgePalette.forConcept(at: index)

                HStack {
                    Text("Section \(index + 1), Machine Learning")
                        .font(RevioDesign.Typography.pageTitle)
                        .foregroundStyle(.white)
                    Spacer()
                    Image("MachineLearningIllustration")
                        .resizable()
                        .scaledToFit()
                        .frame(height: 72)
                }
                .padding(RevioDesign.Spacing.large)
                .background(palette.base, in: RoundedRectangle(cornerRadius: RevioDesign.Radius.large))
            }
        }
        .accessibilityHidden(true)
    }
}

private struct ToastGallery: View {
    private let toasts: [Toast] = [
        .conceptsReady(8), .exercisesReady, .levelReached(3), .conceptDeleted,
        .reviewsDue(Array(previewDueConcepts.prefix(1)))!, .reviewsDue(previewDueConcepts)!,
        .offline, .refreshFailed("Couldn’t update reviews"), .notesFailed
    ]

    var body: some View {
        ScrollView {
            ToastPreviewContent()
                .padding()
        }
        // The toasts stay in place while the cards scroll behind them.
        .overlay {
            VStack(spacing: RevioDesign.Spacing.large) {
                ForEach(toasts) { toast in
                    ToastCapsule(toast: toast, perform: { _ in }, close: {})
                }
            }
            .padding()
        }
        .background(RevioDesign.Colors.tabPageBackground.ignoresSafeArea())
    }
}
#endif

extension ToastHost {
    /// The floating tab bar's height above the safe area, plus a gap.
    static var aboveTabBar: CGFloat { 62 }
}
