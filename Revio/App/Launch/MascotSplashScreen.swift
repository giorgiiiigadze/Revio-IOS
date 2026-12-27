import SwiftUI

@Observable
final class MascotLaunch {
    var isVisible = true
    var headerFrame: CGRect?
    /// True once Rev has flown into the header. Stays false when the splash only fades out.
    fileprivate(set) var hasLanded = false
}

struct MascotDestination: View {
    @Environment(MascotLaunch.self) private var launch: MascotLaunch?
    let size: CGFloat

    private var hasLanded: Bool { launch?.hasLanded == true }

    var body: some View {
        Image("RevMascot")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            // Rev arrives shrinking, so the landing squeezes a little further before springing back.
            .keyframeAnimator(initialValue: 1.0, trigger: hasLanded) { content, scale in
                content.scaleEffect(scale)
            } keyframes: { _ in
                CubicKeyframe(0.86, duration: 0.09)
                SpringKeyframe(1.08, duration: 0.16)
                SpringKeyframe(1, duration: 0.35, spring: .bouncy)
            }
            .sensoryFeedback(trigger: hasLanded) { _, landed in
                landed ? .impact(flexibility: .soft) : nil
            }
            .opacity(launch?.isVisible == true ? 0 : 1)
            .onGeometryChange(for: CGRect.self) { proxy in
                proxy.frame(in: .global)
            } action: { frame in
                if launch?.isVisible == true && !frame.isEmpty {
                    launch?.headerFrame = frame
                }
            }
            .accessibilityLabel("Revio")
    }
}

struct MascotSplashScreen: View {
    /// Matches the LaunchEyes image, which iOS shows at this fixed size before the app draws anything.
    private static let mascotSize: CGFloat = 340

    let launch: MascotLaunch
    let ready: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var destination: CGRect?
    @State private var revealing = false

    var body: some View {
        GeometryReader { proxy in
            let bounds = proxy.frame(in: .global)
            let size = destination?.width ?? Self.mascotSize
            ZStack {
                Color("LaunchBlue")
                    .opacity(revealing ? 0 : 1)

                Image("RevMascot")
                    .resizable()
                    .scaledToFit()
                    .frame(width: size, height: size)
                    .position(
                        x: (destination?.midX ?? bounds.midX) - bounds.minX,
                        y: (destination?.midY ?? bounds.midY) - bounds.minY
                    )
                    .opacity(revealing && destination == nil ? 0 : 1)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading Revio")
        .task(id: ready) {
            guard ready else { return }
            // The navigation bar can finish laying out after the tabs appear.
            if !reduceMotion {
                for _ in 0..<30 {
                    if launch.headerFrame != nil { break }
                    try? await Task.sleep(for: .milliseconds(16))
                    guard !Task.isCancelled else { return }
                }
            }
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled else { return }
            let target = !reduceMotion ? launch.headerFrame : nil
            withAnimation(.timingCurve(0.18, 0.68, 0.32, 1, duration: target == nil ? 0.22 : 0.48), completionCriteria: .removed) {
                destination = target
                revealing = true
            } completion: {
                launch.isVisible = false
                launch.hasLanded = target != nil
            }
        }
    }
}
