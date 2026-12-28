import Domain
import Foundation

enum PetSpot: Hashable {
    case left, back, center, right
    /// 먹을 때만 쓰는 고정 자리예요.
    case foodBowl

    /// 서거나 엎드려 쉬는 자리예요. 사료그릇과 겹치지 않아요.
    static let resting: [PetSpot] = [.left, .back, .center, .right]
}

struct PetPlacement: Hashable {
    var spot: PetSpot
    var pose: PetPose
    var isFlipped: Bool

    /// 그릇이 화면 왼쪽에 있어서, 몸이 화면 안쪽에 오도록 왼쪽을 보고 먹어요.
    static let eating = Self(spot: .foodBowl, pose: .eat, isFlipped: true)

    static func random(avoiding previous: PetSpot?, using generator: inout some RandomNumberGenerator) -> Self {
        let spots = PetSpot.resting.filter { $0 != previous }
        return Self(
            spot: spots.randomElement(using: &generator) ?? .center,
            pose: [.stand, .lie].randomElement(using: &generator) ?? .stand,
            isFlipped: Bool.random(using: &generator)
        )
    }
}

/// 구간은 기분 게이지 색이 바뀌는 기준과 같아요.
enum MoodFeeling: Equatable {
    case bad, soso, good

    init(mood: PetMood) {
        switch mood.value {
        case ...20: self = .bad
        case ...50: self = .soso
        default: self = .good
        }
    }

    var thoughts: [String] {
        switch self {
        case .bad: ["속상해…", "기운이 없어…", "나 좀 봐 줘…"]
        case .soso: ["심심해…", "뭐 하고 놀지?", "놀아 줬으면…"]
        case .good: ["기분 좋다!", "행복해!", "오늘 최고야!"]
        }
    }
}
