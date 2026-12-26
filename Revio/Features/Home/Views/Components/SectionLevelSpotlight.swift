import SwiftUI

/// The light that opens in a selected level's disc, with Rev flipping out of it.
/// Center it on the disc's face; Rev rests about one face width above
/// and reaches about one and a half at the top of the flip.
struct SectionLevelSpotlight: View {
    let isOn: Bool
    let faceWidth: CGFloat
    /// Height of the disc's face relative to its width.
    let tilt: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isLit = false
    @State private var isRevOut = false
    @State private var flipCount = 0

    var body: some View {
        let lightWidth = faceWidth * 0.81
        let lightHeight = lightWidth * tilt
        let revSize = faceWidth * 0.74
        let revHeight = faceWidth * 0.62

        ZStack {
            if isLit {
                Ellipse()
                    .fill(.white)
                    .frame(width: lightWidth, height: lightHeight)
                    .shadow(color: .white.opacity(0.8), radius: faceWidth * 0.05)
                    .transition(.scale.combined(with: .opacity))

                beam(width: lightWidth, height: faceWidth * 0.76)
                    .transition(.scale(scale: 0, anchor: .bottom).combined(with: .opacity))
            }

            KeyframeAnimator(initialValue: RevFlip(), trigger: flipCount) { flip in
                ZStack {
                    if isRevOut {
                        RevIdleMascot(size: revSize)
                            .rotationEffect(.degrees(flip.turn))
                            .scaleEffect(x: 1 + 0.1 * flip.squash, y: 1 - 0.14 * flip.squash, anchor: .bottom)
                            .offset(y: -revHeight - faceWidth * flip.lift)
                            // Start with Rev's top just below the opening's front rim.
                            .transition(.offset(y: revHeight + (revSize + lightHeight) / 2))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } keyframes: { _ in
                KeyframeTrack(\.lift) {
                    LinearKeyframe(0, duration: 0.18)
                    LinearKeyframe(0.55, duration: 0.36, timingCurve: .easeOut)
                    LinearKeyframe(0, duration: 0.3, timingCurve: .easeIn)
                }
                KeyframeTrack(\.turn) {
                    LinearKeyframe(0, duration: 0.26)
                    LinearKeyframe(360, duration: 0.54, timingCurve: .easeInOut)
                }
                KeyframeTrack(\.squash) {
                    LinearKeyframe(0, duration: 0.14)
                    CubicKeyframe(-0.8, duration: 0.14)
                    CubicKeyframe(0, duration: 0.24)
                    LinearKeyframe(0, duration: 0.32)
                    CubicKeyframe(1, duration: 0.08)
                    CubicKeyframe(-0.35, duration: 0.12)
                    CubicKeyframe(0, duration: 0.14)
                }
            }
            .frame(width: faceWidth * 2, height: faceWidth * 4)
            .mask {
                OpeningMask(openingSize: CGSize(width: lightWidth, height: lightHeight))
            }
        }
        // Rev overflows the disc without affecting layout or taps.
        .frame(width: faceWidth, height: faceWidth * tilt)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: isOn, initial: true) { _, isOn in
            show(isOn)
        }
    }

    private func beam(width: CGFloat, height: CGFloat) -> some View {
        LinearGradient(colors: [.white.opacity(0), .white.opacity(0.75)], startPoint: .top, endPoint: .bottom)
            .frame(width: width, height: height)
            .offset(y: -height / 2)
    }

    private func show(_ isOn: Bool) {
        guard !reduceMotion else {
            isLit = isOn
            isRevOut = isOn
            return
        }
        withAnimation(isOn ? .easeOut(duration: 0.22) : .easeIn(duration: 0.15).delay(0.15)) {
            isLit = isOn
        }
        withAnimation(isOn ? .easeOut(duration: 0.3).delay(0.14) : .easeIn(duration: 0.2)) {
            isRevOut = isOn
        }
        if isOn { flipCount += 1 }
    }
}

/// Rev's movement on the way out, on top of rising through the opening.
nonisolated private struct RevFlip {
    /// Extra height above the resting place, relative to the face width.
    var lift: CGFloat = 0
    var turn: Double = 0
    var squash: CGFloat = 0
}

/// Everything above the opening's front rim, so Rev appears to come from inside the disc.
private struct OpeningMask: Shape {
    let openingSize: CGSize

    func path(in rect: CGRect) -> Path {
        let opening = CGRect(
            x: rect.midX - openingSize.width / 2,
            y: rect.midY - openingSize.height / 2,
            width: openingSize.width,
            height: openingSize.height
        )
        let above = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height / 2)

        return Path(ellipseIn: opening).union(Path(above))
    }
}
