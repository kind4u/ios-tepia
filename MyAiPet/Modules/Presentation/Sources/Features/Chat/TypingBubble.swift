import DesignSystem
import SwiftUI

/// 답을 기다리는 동안 점 세 개가 차례로 튀어 올라요.
struct TypingBubble: View {
    static let scrollID = "typingBubble"

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let dotSize: CGFloat = 8
    private static let hop: CGFloat = 5
    private static let period: Double = 1.1
    private static let stagger: Double = 0.16

    var body: some View {
        TimelineView(.animation) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { index in
                    let lift = Self.lift(at: time - Double(index) * Self.stagger)
                    Circle()
                        .fill(Brand.accent)
                        .frame(width: Self.dotSize, height: Self.dotSize)
                        .opacity(0.4 + 0.6 * lift)
                        .offset(y: reduceMotion ? 0 : -Self.hop * lift)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
        .padding(.leading, BubbleShape.tailWidth)
        .background(BubbleShape(tail: .bottomLeading).fill(Brand.surface))
        .accessibilityElement()
        .accessibilityLabel("답을 기다리는 중")
    }

    private static func lift(at time: Double) -> Double {
        let phase = time.truncatingRemainder(dividingBy: period) / (period * 0.5)
        return phase < 1 ? sin(phase * .pi) : 0
    }
}

#Preview {
    TypingBubble()
}
