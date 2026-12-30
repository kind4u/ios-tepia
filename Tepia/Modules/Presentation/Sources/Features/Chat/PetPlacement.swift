import DesignSystem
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
        case .bad: ["😢", "💔", "😞"]
        case .soso: ["🥱", "😐", "💭"]
        case .good: ["😊", "❤️", "🎵"]
        }
    }
}

enum PetThought {
    static let hungry = ["🍖", "🥣", "🤤"]
    static let everyday = ["💤", "🐾"]

    /// 없는 장난감을 떠올리지 않도록, 지금 놓인 장난감만 후보에 넣어요.
    static func candidates(mood: PetMood, bowl: BowlLevel, toy: DecorationItem? = nil) -> [String] {
        let feelings = MoodFeeling(mood: mood).thoughts
        return bowl == .empty ? hungry + feelings : feelings + everyday + (toy.map { [about($0)] } ?? [])
    }

    static func about(_ item: DecorationItem) -> String {
        switch item {
        case .dentalChew: "🦴"
        case .cookiePlate: "🍪"
        case .tennisBall, .rope, .duck, .noseWork, .shibaDoll: "🎾"
        default: "✨"
        }
    }
}
