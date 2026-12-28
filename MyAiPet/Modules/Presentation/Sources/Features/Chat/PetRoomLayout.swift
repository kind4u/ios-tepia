import SwiftUI

/// 방 안 물건의 위치를 계산해요. 좌표는 화면 크기에 대한 비율이라 세로 화면을 꽉 채울 때 맞아요.
struct PetRoomLayout {
    let size: CGSize

    private static let petSizeRatio: CGFloat = 0.16
    private static let spritePixels: CGFloat = 128
    private static let spriteBottomMargin: CGFloat = 8
    private static let bowlPixels = CGSize(width: 38, height: 26)
    private static let bowlBottom = UnitPoint(x: 0.32, y: 0.52)
    /// 그릇 그림에서 사료가 담긴 곳의 가운데예요.
    private static let kibble = UnitPoint(x: 0.5, y: 0.33)

    private var petSize: CGFloat { size.height * Self.petSizeRatio }
    private var pixel: CGFloat { petSize / Self.spritePixels }

    var bowlFrame: CGRect {
        let (width, height) = (Self.bowlPixels.width * pixel, Self.bowlPixels.height * pixel)
        return CGRect(
            x: size.width * Self.bowlBottom.x - width / 2,
            y: size.height * Self.bowlBottom.y - height,
            width: width, height: height
        )
    }

    /// `mouth`는 뒤집기 전 그림에서 주둥이의 위치이고, 먹을 때만 써요.
    func petFrame(_ placement: PetPlacement, mouth: UnitPoint) -> CGRect {
        let pet = CGRect(x: 0, y: 0, width: petSize, height: petSize)
        guard let feet = placement.spot.feet else {
            let bowl = bowlFrame
            let from = Self.point(mouth, in: pet, isFlipped: placement.isFlipped)
            return pet.offsetBy(
                dx: bowl.minX + bowl.width * Self.kibble.x - from.x,
                dy: bowl.minY + bowl.height * Self.kibble.y - from.y
            )
        }
        return pet.offsetBy(
            dx: size.width * feet.x - petSize / 2,
            dy: size.height * feet.y - petSize + Self.spriteBottomMargin * pixel
        )
    }

    static func point(_ point: UnitPoint, in frame: CGRect, isFlipped: Bool) -> CGPoint {
        CGPoint(
            x: frame.minX + frame.width * (isFlipped ? 1 - point.x : point.x),
            y: frame.minY + frame.height * point.y
        )
    }
}

extension PetSpot {
    /// 발이 닿는 곳이에요. 먹는 자리는 발이 아니라 주둥이를 그릇에 맞춰서 nil이에요.
    fileprivate var feet: UnitPoint? {
        switch self {
        case .left: UnitPoint(x: 0.28, y: 0.47)
        case .back: UnitPoint(x: 0.5, y: 0.465)
        case .center: UnitPoint(x: 0.63, y: 0.505)
        case .right: UnitPoint(x: 0.76, y: 0.485)
        case .foodBowl: nil
        }
    }
}
