import Core
import Domain
import Testing
@testable import Data

@Suite("RoomDecorationDTO")
struct RoomDecorationDTOTests {
    @Test("설치한 아이템과 보유한 아이템을 옮기고, 모르는 아이템과 자리가 맞지 않는 아이템은 비운다")
    func toDomain_mapsKnownItems() throws {
        let snapshot = try RoomDecorationDTO.toDomain(.object([
            "installed": .object(["large": .string("sledSofa"), "small": .string("future"), "rug": .string("desk"), "toy": .null]),
            "owned": .object([
                "large": .object(["sledSofa": .bool(true), "desk": .bool(false), "future": .bool(true)]),
                "toy": .object(["duck": .bool(true)]),
            ]),
        ]))
        #expect(snapshot == RoomDecorationSnapshot(decoration: RoomDecoration([.sledSofa]), ownedItems: [.sledSofa, .duck]))
    }

    @Test("꾸민 적이 없으면 nil 이고, 모두 비운 방과 구분한다")
    func toDomain_withoutDecoration() throws {
        #expect(try RoomDecorationDTO.toDomain(.object(["installed": .null, "owned": .object([:])])).decoration == nil)
        #expect(try RoomDecorationDTO.toDomain(.object(["installed": .object([:]), "owned": .object([:])])).decoration == RoomDecoration())
    }

    @Test("비운 자리는 null 로 보낸다")
    func body_sendsNullForEmptySlots() {
        #expect(RoomDecorationDTO.body(from: RoomDecoration([.checkRug])) == .object([
            "large": .null, "small": .null, "rug": .string("checkRug"), "toy": .null,
        ]))
    }
}
