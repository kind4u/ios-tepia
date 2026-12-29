import DesignSystem
import Domain
import SwiftUI

/// 방 안 물건의 위치를 계산해요. 좌표는 화면 크기에 대한 비율이라 세로 화면을 꽉 채울 때 맞아요.
struct PetRoomLayout {
    let size: CGSize

    fileprivate static let petSizeRatio: CGFloat = 0.16
    fileprivate static let spritePixels: CGFloat = 128
    private static let spriteBottomMargin: CGFloat = 8
    private static let bowlPixels = CGSize(width: 38, height: 26)
    private static let bowlBottom = UnitPoint(x: 0.32, y: 0.52)
    /// 그릇 그림에서 사료가 담긴 곳의 가운데예요.
    private static let kibble = UnitPoint(x: 0.5, y: 0.33)

    private var petSize: CGFloat { size.height * Self.petSizeRatio }
    private var pixel: CGFloat { petSize / Self.spritePixels }

    /// 배경은 화면을 꽉 채우고 넘치는 부분이 양쪽으로 똑같이 잘려서, 가구도 같은 비율로 옮겨요.
    func sceneFrame(_ frame: CGRect) -> CGRect {
        let canvas = RoomTemplate.canvas
        let scale = max(size.width / canvas.width, size.height / canvas.height)
        return CGRect(
            x: (size.width - canvas.width * scale) / 2 + frame.minX * scale,
            y: (size.height - canvas.height * scale) / 2 + frame.minY * scale,
            width: frame.width * scale, height: frame.height * scale
        )
    }

    func decorationFrame(_ item: DecorationItem, imageSize: CGSize, in room: RoomTemplate) -> CGRect {
        let scale = item.canvasScale
        let (width, height) = (imageSize.width * scale, imageSize.height * scale)
        let bottom = room.bottom(of: item.slot)
        return sceneFrame(CGRect(x: bottom.x - width / 2, y: bottom.y - height, width: width, height: height))
    }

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

extension DecorationItem {
    /// 희귀 견종 전용은 도트를 촘촘하게 두 배로 그려서 절반으로 줄여 놓아요.
    var isFinelyDrawn: Bool { requiredBreedCode != nil }

    /// 그림 한 픽셀이 배경 그림에서 차지하는 크기예요. 간식과 장난감은 테피와 도트 크기를 맞춰요.
    fileprivate var canvasScale: CGFloat {
        if isFinelyDrawn { return 0.5 }
        return slot == .toy ? RoomTemplate.canvas.height * PetRoomLayout.petSizeRatio / PetRoomLayout.spritePixels : 1
    }
}

extension RoomTemplate {
    /// 한 번도 꾸미지 않은 방의 모습이에요.
    var defaultDecoration: RoomDecoration {
        switch self {
        case .study: RoomDecoration([.desk, .plant])
        case .cozy: RoomDecoration([.largePlant, .ovalRug])
        case .garden: RoomDecoration([.monstera, .stripedRug])
        }
    }

    /// 아이템 아랫변의 가운데가 놓이는 곳이에요. 세로로 긴 화면에서는 배경 양옆이 잘려서 가운데 82% 안에 둬요.
    fileprivate func bottom(of slot: DecorationSlot) -> CGPoint {
        switch (slot, self) {
        case (.rug, _): CGPoint(x: 378, y: 764)
        case (.toy, _): CGPoint(x: 590, y: 718)
        case (.large, .study): CGPoint(x: 240, y: 606)
        case (.large, .cozy): CGPoint(x: 535, y: 606)
        case (.large, .garden): CGPoint(x: 222, y: 606)
        case (.small, .study): CGPoint(x: 560, y: 610)
        case (.small, .cozy): CGPoint(x: 165, y: 610)
        case (.small, .garden): CGPoint(x: 590, y: 610)
        }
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
