import SwiftUI

/// 견종·나이 단계·자세별 픽셀 이미지예요. `Pets` 에셋 폴더에 `{견종}_{단계}_{자세}` 이름으로 들어 있어요.
public enum PetSprite {
    public static func image(named name: String) -> UIImage? {
        UIImage(named: name, in: .module, with: nil)
    }

    /// 그림에서 머리 꼭대기의 위치예요. 자세마다 머리 위치가 달라서, 가장 높은 몇 줄에 있는 픽셀의 가운데로 찾아요.
    @MainActor
    public static func headTop(named name: String) -> UnitPoint {
        landmark("head/\(name)", fallback: UnitPoint(x: 0.5, y: 0.1)) {
            image(named: name)?.cgImage.flatMap(PixelMask.init)?.headTop
        }
    }

    /// 먹는 그림에서 주둥이 끝의 위치예요. 먹는 그림은 모두 오른쪽을 봐요.
    @MainActor
    public static func mouth(named name: String) -> UnitPoint {
        landmark("mouth/\(name)", fallback: UnitPoint(x: 0.85, y: 0.93)) {
            image(named: name)?.cgImage.flatMap(PixelMask.init)?.mouth
        }
    }

    @MainActor private static var landmarks: [String: UnitPoint] = [:]

    @MainActor
    private static func landmark(_ key: String, fallback: UnitPoint, find: () -> UnitPoint?) -> UnitPoint {
        if let cached = landmarks[key] { return cached }
        let point = find() ?? fallback
        landmarks[key] = point
        return point
    }
}

private struct PixelMask {
    let width: Int
    let height: Int
    private let alpha: [UInt8]

    init?(_ image: CGImage) {
        let (width, height) = (image.width, image.height)
        var alpha = [UInt8](repeating: 0, count: width * height)
        let drawn = alpha.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        self.width = width
        self.height = height
        self.alpha = alpha
    }

    var headTop: UnitPoint? {
        guard let top = (0..<height).first(where: { row in (0..<width).contains { isOpaque($0, row) } }) else { return nil }
        return point(centerOf: 0..<width, rows: top..<min(top + 6, height), y: top)
    }

    /// 오른쪽 끝 20칸이 머리라서, 그 안에서 가장 낮은 곳이 주둥이예요.
    var mouth: UnitPoint? {
        guard let right = (0..<width).last(where: { column in (0..<height).contains { isOpaque(column, $0) } }) else { return nil }
        let head = max(0, right - 19)..<(right + 1)
        guard let bottom = (0..<height).last(where: { row in head.contains { isOpaque($0, row) } }) else { return nil }
        return point(centerOf: head, rows: max(0, bottom - 3)..<(bottom + 1), y: bottom)
    }

    private func isOpaque(_ column: Int, _ row: Int) -> Bool { alpha[row * width + column] > 127 }

    private func point(centerOf columns: Range<Int>, rows: Range<Int>, y: Int) -> UnitPoint {
        let opaque = columns.filter { column in rows.contains { isOpaque(column, $0) } }
        let center = CGFloat(opaque.reduce(0, +)) / CGFloat(max(1, opaque.count))
        return UnitPoint(x: (center + 0.5) / CGFloat(width), y: CGFloat(y) / CGFloat(height))
    }
}

/// 입양 장소 건물 이미지예요. `Buildings` 에셋 폴더에 서버의 입양 장소 코드 이름으로 들어 있어요.
public enum BuildingSprite {
    public static func image(sourceCode: String) -> UIImage? {
        UIImage(named: "Buildings/\(sourceCode)", in: .module, with: nil)
    }
}

/// 가구 없이 벽, 바닥, 창문만 있는 방 배경이에요. 벽과 바닥의 경계 높이가 모두 같아서 테피와 소품을 같은 좌표에 놓을 수 있어요.
public enum RoomTemplate: String, CaseIterable, Sendable {
    case study, cozy, garden

    /// 배경 그림의 픽셀 크기예요. 가구 위치도 이 크기를 기준으로 적어요.
    public static let canvas = CGSize(width: 756, height: 1344)

    public var image: Image { Image("Rooms/\(rawValue)", bundle: .module) }

    /// 기본 그림의 창 밖이 이 시간대가 아니면, 창 유리 부분만 덮는 투명 그림을 돌려줘요.
    public func windowOverlay(at time: TimeOfDay) -> Image? {
        time == paintedTime ? nil : Image("Rooms/\(rawValue)_\(time.rawValue)", bundle: .module)
    }

    private var paintedTime: TimeOfDay {
        switch self {
        case .study, .garden: .day
        case .cozy: .evening
        }
    }
}

/// 방에 놓는 가구와 소품이에요. `Furniture` 에셋 폴더에 서버의 아이템 코드 이름으로 들어 있어요.
public enum FurnitureSprite {
    public static func image(named name: String) -> UIImage? {
        UIImage(named: "Furniture/\(name)", in: .module, with: nil)
    }
}

public enum TimeOfDay: String, CaseIterable, Sendable {
    case day, evening, night

    public init(date: Date, calendar: Calendar = .current) {
        switch calendar.component(.hour, from: date) {
        case 6..<17: self = .day
        case 17..<20: self = .evening
        default: self = .night
        }
    }
}

public enum BowlLevel: String, CaseIterable, Sendable {
    case full, half, empty
}

public enum SceneSprite {
    public static func foodBowl(_ level: BowlLevel) -> Image {
        switch level {
        case .full: Image("Scene/foodBowl", bundle: .module)
        case .half: Image("Scene/foodBowlHalf", bundle: .module)
        case .empty: Image("Scene/foodBowlEmpty", bundle: .module)
        }
    }

    public static let greeting = Image("Scene/greeting", bundle: .module)
    public static let walk = Image("Scene/walk", bundle: .module)
    public static let logo = Image("Scene/logo", bundle: .module)
    /// 성장 소개의 왼쪽 자리에서 오른쪽을 보는 시바견이에요.
    public static let growthPuppy = Image("Scene/growthPuppy", bundle: .module)
    public static let growthAdult = Image("Scene/growthAdult", bundle: .module)
}
