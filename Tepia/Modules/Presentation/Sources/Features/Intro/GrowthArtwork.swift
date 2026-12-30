import DesignSystem
import Domain
import SwiftUI

/// 자라는 순서대로 왼쪽 위부터 번개 모양으로 놓고, 아직 못 본 모습은 윤곽만 보여 줘요.
struct GrowthArtwork: View {
    private static let petSize: CGFloat = 132
    private static let centers = [
        UnitPoint(x: 0.2, y: 0.18), UnitPoint(x: 0.8, y: 0.38),
        UnitPoint(x: 0.2, y: 0.62), UnitPoint(x: 0.8, y: 0.82),
    ]

    var body: some View {
        GeometryReader { proxy in
            let points = Self.centers.map { CGPoint(x: $0.x * proxy.size.width, y: $0.y * proxy.size.height) }
            ForEach(Array(zip(LifeStage.allCases, points)), id: \.0) { stage, point in
                pet(stage)
                    .foregroundStyle(.primary.opacity(0.45))
                    .frame(width: Self.petSize, height: Self.petSize)
                    .position(point)
            }
            ForEach(Array(zip(points, points.dropFirst()).enumerated()), id: \.offset) { _, pair in
                ArchedArrow(from: pair.0, to: pair.1, inset: Self.petSize / 2)
                    .fill(Brand.accent)
            }
        }
    }

    @ViewBuilder private func pet(_ stage: LifeStage) -> some View {
        switch stage {
        case .puppy: facingRight(SceneSprite.growthPuppy)
        case .adult: facingRight(SceneSprite.growthAdult.renderingMode(.template))
        case .young, .senior: PetImage(breedCode: "shiba", stage: stage, isSilhouette: true)
        }
    }

    private func facingRight(_ image: Image) -> some View {
        image
            .resizable()
            .interpolation(.none)
            .scaledToFit()
    }
}

private struct ArchedArrow: Shape {
    let from: CGPoint
    let to: CGPoint
    let inset: CGFloat

    private static let headLength: CGFloat = 14
    private static let headHalfWidth: CGFloat = 8

    func path(in rect: CGRect) -> Path {
        let direction: CGFloat = to.x > from.x ? 1 : -1
        let start = CGPoint(x: from.x + direction * inset, y: from.y + 12)
        let tip = CGPoint(x: to.x - direction * inset, y: to.y - 20)
        let control = CGPoint(x: start.x + (tip.x - start.x) * 0.6, y: start.y - 20)
        let angle = atan2(tip.y - control.y, tip.x - control.x)
        let base = CGPoint(x: tip.x - cos(angle) * Self.headLength, y: tip.y - sin(angle) * Self.headLength)
        let wing = CGVector(dx: -sin(angle) * Self.headHalfWidth, dy: cos(angle) * Self.headHalfWidth)

        let shaft = Path { path in
            path.move(to: start)
            path.addQuadCurve(to: base, control: control)
        }
        let head = Path { path in
            path.addLines([
                tip,
                CGPoint(x: base.x + wing.dx, y: base.y + wing.dy),
                CGPoint(x: base.x - wing.dx, y: base.y - wing.dy),
            ])
            path.closeSubpath()
        }
        return shaft.strokedPath(StrokeStyle(lineWidth: 4, lineCap: .round)).union(head)
    }
}
