public enum DecorationSlot: String, CaseIterable, Identifiable, Sendable {
    case room, large, small, rug, toy

    public var id: Self { self }

    public var label: String {
        switch self {
        case .room: "방"
        case .large: "큰 가구"
        case .small: "소품"
        case .rug: "러그"
        case .toy: "장난감"
        }
    }

    /// 방 배경은 늘 하나를 적용해야 해요.
    public var canBeEmpty: Bool { self != .room }

    public var items: [DecorationItem] { DecorationItem.allCases.filter { $0.slot == self } }
}

/// 이름은 서버의 아이템 코드이자 에셋 이름이에요. 방 배경은 `Rooms`, 나머지는 `Furniture` 폴더에 있어요.
public enum DecorationItem: String, CaseIterable, Identifiable, Sendable {
    case study, cozy, garden
    case desk, bookshelf, fabricSofa, leatherSofa, largePlant, monstera, sledSofa
    case plant, furHouse, tent, crate, waterDispenser, snowTable
    case ovalRug, stripedRug, checkRug, pawRug, boneRug, flowerRug, cloudRug
    case dentalChew, cookiePlate, tennisBall, rope, duck, noseWork, shibaDoll

    public var id: Self { self }

    public var slot: DecorationSlot {
        switch self {
        case .study, .cozy, .garden: .room
        case .desk, .bookshelf, .fabricSofa, .leatherSofa, .largePlant, .monstera, .sledSofa: .large
        case .plant, .furHouse, .tent, .crate, .waterDispenser, .snowTable: .small
        case .ovalRug, .stripedRug, .checkRug, .pawRug, .boneRug, .flowerRug, .cloudRug: .rug
        case .dentalChew, .cookiePlate, .tennisBall, .rope, .duck, .noseWork, .shibaDoll: .toy
        }
    }

    /// 희귀 견종 전용 아이템이면 그 견종 코드예요. 보유 여부는 서버가 정하고, 여기서는 표시할 때만 써요.
    public var requiredBreedCode: String? {
        switch self {
        case .sledSofa: "siberianHusky"
        case .snowTable: "greatPyrenees"
        case .cloudRug: "samoyed"
        case .shibaDoll: "shiba"
        default: nil
        }
    }

    public var label: String {
        switch self {
        case .study: "서재"
        case .cozy: "거실"
        case .garden: "정원방"
        case .desk: "책상"
        case .bookshelf: "책장"
        case .fabricSofa: "패브릭 소파"
        case .leatherSofa: "가죽 소파"
        case .largePlant: "큰 화분"
        case .monstera: "몬스테라"
        case .sledSofa: "눈썰매 소파"
        case .plant: "작은 화분"
        case .furHouse: "털 개집"
        case .tent: "텐트집"
        case .crate: "철창집"
        case .waterDispenser: "급수기"
        case .snowTable: "설산 협탁"
        case .ovalRug: "타원 러그"
        case .stripedRug: "줄무늬 러그"
        case .checkRug: "체크 러그"
        case .pawRug: "발바닥 러그"
        case .boneRug: "뼈다귀 러그"
        case .flowerRug: "꽃 러그"
        case .cloudRug: "뭉게구름 러그"
        case .dentalChew: "개껌"
        case .cookiePlate: "쿠키"
        case .tennisBall: "테니스공"
        case .rope: "로프"
        case .duck: "오리 인형"
        case .noseWork: "노즈워크"
        case .shibaDoll: "미니 시바"
        }
    }
}

/// 자리마다 놓은 아이템이에요. 없는 자리는 비운 거예요.
public struct RoomDecoration: Equatable, Sendable {
    /// 한 번도 꾸미지 않은 방의 모습이에요.
    public static let initial = RoomDecoration([.study, .desk, .plant])

    private var items: [DecorationSlot: DecorationItem] = [:]

    public init(_ items: [DecorationItem] = []) {
        for item in items { self.items[item.slot] = item }
    }

    public subscript(slot: DecorationSlot) -> DecorationItem? { items[slot] }

    public mutating func place(_ item: DecorationItem) { items[item.slot] = item }

    public mutating func clear(_ slot: DecorationSlot) { items[slot] = nil }
}

public struct RoomDecorationSnapshot: Equatable, Sendable {
    /// 한 번도 꾸미지 않았으면 nil이고, `RoomDecoration.initial`을 보여 줘요.
    public var decoration: RoomDecoration?
    public var ownedItems: Set<DecorationItem>

    public init(decoration: RoomDecoration? = nil, ownedItems: Set<DecorationItem> = []) {
        self.decoration = decoration
        self.ownedItems = ownedItems
    }
}
