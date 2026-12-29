import DesignSystem
import SwiftUI

/// 희귀 견종 카드의 진주색 배경이에요. 작은 별이 천천히 깜빡이고, 가끔 옅은 빛이 한 번 지나가요.
struct PearlBackground: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var start = Date.now

    private struct Sparkle {
        let x: CGFloat
        let y: CGFloat
        let radius: CGFloat
        let period: Double
        let phase: Double
    }

    /// 글자를 가리지 않게 테피 그림 둘레와 카드 가장자리에만 둬요.
    private static let sparkles = [
        Sparkle(x: 0.05, y: 0.14, radius: 5, period: 3.6, phase: 0),
        Sparkle(x: 0.29, y: 0.1, radius: 4, period: 4.4, phase: 0.45),
        Sparkle(x: 0.08, y: 0.8, radius: 4, period: 4, phase: 0.7),
        Sparkle(x: 0.2, y: 0.88, radius: 6, period: 5, phase: 0.25),
        Sparkle(x: 0.8, y: 0.09, radius: 4, period: 4.8, phase: 0.85),
    ]
    private static let sheenInterval: Double = 6
    private static let sheenDuration: Double = 1.6
    private static let sheenDelay: Double = 0.8

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { timeline in
            let elapsed = timeline.date.timeIntervalSince(start)
            Canvas { context, size in
                if !reduceMotion {
                    drawSheen(in: context, size: size, elapsed: elapsed)
                }
                for sparkle in Self.sparkles {
                    draw(sparkle, in: context, size: size, elapsed: elapsed)
                }
            }
        }
        .background(Brand.pearl)
        .accessibilityHidden(true)
    }

    private func draw(_ sparkle: Sparkle, in context: GraphicsContext, size: CGSize, elapsed: Double) {
        let wave = (sin((elapsed / sparkle.period + sparkle.phase) * 2 * .pi) + 1) / 2
        let glow = reduceMotion ? 0.6 : wave * wave
        let radius = sparkle.radius * (0.6 + 0.4 * glow)
        let center = CGPoint(x: size.width * sparkle.x, y: size.height * sparkle.y)
        let frame = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)

        var context = context
        context.opacity = glow * 0.8
        context.fill(Self.star(in: frame), with: .style(Brand.rare))
    }

    private func drawSheen(in context: GraphicsContext, size: CGSize, elapsed: Double) {
        guard elapsed >= Self.sheenDelay else { return }
        let progress = (elapsed - Self.sheenDelay).truncatingRemainder(dividingBy: Self.sheenInterval) / Self.sheenDuration
        guard progress < 1 else { return }

        let width = size.width * 0.35
        let slant = size.height * 0.4
        let x = -width - slant + (size.width + width + slant * 2) * progress
        let peak = Color.white.opacity(colorScheme == .dark ? 0.1 : 0.5)
        var context = context
        context.concatenate(CGAffineTransform(a: 1, b: 0, c: -slant / size.height, d: 1, tx: slant, ty: 0))
        context.fill(
            Path(CGRect(x: x, y: 0, width: width, height: size.height)),
            with: .linearGradient(
                Gradient(colors: [.white.opacity(0), peak, .white.opacity(0)]),
                startPoint: CGPoint(x: x, y: 0),
                endPoint: CGPoint(x: x + width, y: 0)
            )
        )
    }

    private static func star(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.midY), control: center)
        path.addQuadCurve(to: CGPoint(x: rect.midX, y: rect.maxY), control: center)
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.midY), control: center)
        path.addQuadCurve(to: CGPoint(x: rect.midX, y: rect.minY), control: center)
        return path
    }
}
