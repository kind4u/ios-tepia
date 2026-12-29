import Core
import Domain

enum RoomDecorationDTO {
    static func toDomain(_ json: JSONValue) throws -> RoomDecorationSnapshot {
        guard let owned = json["owned"], case .object = owned else { throw ClaudeError.unexpectedResponse }
        return RoomDecorationSnapshot(
            decoration: json["installed"].flatMap(decoration),
            ownedItems: Set(DecorationItem.allCases.filter { owned[$0.slot.rawValue]?[$0.rawValue]?.boolValue == true })
        )
    }

    static func body(from decoration: RoomDecoration) -> JSONValue {
        .object(Dictionary(uniqueKeysWithValues: DecorationSlot.allCases.map { slot in
            (slot.rawValue, decoration[slot].map { .string($0.rawValue) } ?? .null)
        }))
    }

    /// 앱이 아직 모르는 아이템은 빈 자리로 둬요.
    private static func decoration(_ json: JSONValue) -> RoomDecoration? {
        guard case .object = json else { return nil }
        return RoomDecoration(DecorationSlot.allCases.compactMap { slot in
            json[slot.rawValue]?.stringValue.flatMap(DecorationItem.init).flatMap { $0.slot == slot ? $0 : nil }
        })
    }
}
