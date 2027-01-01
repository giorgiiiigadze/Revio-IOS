import SwiftUI

/// Six dots to hold the tile by, replaced by the result once the answer is graded.
struct TileMark: View {
    let isRight: Bool?
    let color: Color

    var body: some View {
        ZStack {
            if let isRight {
                Image(systemName: isRight ? "checkmark" : "xmark")
                    .font(.system(size: 15, weight: .heavy))
            } else {
                HStack(spacing: 3) {
                    ForEach(0..<2, id: \.self) { _ in
                        VStack(spacing: 2) {
                            ForEach(0..<3, id: \.self) { _ in Circle().frame(width: 5, height: 5) }
                        }
                    }
                }
            }
        }
        .foregroundStyle(color)
        .frame(width: 18, height: 20)
        .accessibilityHidden(true)
    }
}
