import DesignSystem
import Domain
import SwiftUI
import Testing
@testable import Presentation

@Suite("방 배치")
@MainActor
struct PetRoomLayoutTests {
    private nonisolated static let screens = [
        CGSize(width: 375, height: 667),
        CGSize(width: 390, height: 844),
        CGSize(width: 402, height: 874),
        CGSize(width: 440, height: 956),
    ]

    @Test("쉬는 자리에서는 테피가 사료그릇과 겹치지 않는다", arguments: screens, PetSpot.resting)
    func resting_neverOverlapsBowl(screen: CGSize, spot: PetSpot) {
        let layout = PetRoomLayout(size: screen)
        for isFlipped in [false, true] {
            let placement = PetPlacement(spot: spot, pose: .lie, isFlipped: isFlipped)
            let pet = layout.petFrame(placement, mouth: .center)
            let margin = pet.height * 8 / 128
            let body = CGRect(x: pet.minX, y: pet.minY, width: pet.width, height: pet.height - margin)
            #expect(!body.intersects(layout.bowlFrame))
        }
    }

    @Test("아이템마다 그림이 있고, 어느 방과 화면에서든 거의 잘리지 않는다", arguments: DecorationItem.allCases.filter { $0.slot != .room }, RoomTemplate.allCases)
    func decoration_staysOnScreen(item: DecorationItem, room: RoomTemplate) throws {
        let image = try #require(FurnitureSprite.image(named: item.rawValue))
        for screen in Self.screens {
            let frame = PetRoomLayout(size: screen).decorationFrame(item, imageSize: image.size, in: room)
            let visible = frame.intersection(CGRect(origin: .zero, size: screen))
            #expect(visible.width > frame.width * 0.94)
        }
    }

    @Test("방 아이템마다 배경이 있다")
    func room_matchesTemplate() {
        #expect(DecorationSlot.room.items.map(\.rawValue) == RoomTemplate.allCases.map(\.rawValue))
        #expect(RoomDecoration([.garden]).room == .garden)
        #expect(RoomDecoration().room == .study)
    }

    @Test("가장 큰 가구와 소품을 놓아도 서로 많이 겹치지 않는다", arguments: RoomTemplate.allCases)
    func decoration_largeAndSmallKeepDistance(room: RoomTemplate) throws {
        let layout = PetRoomLayout(size: CGSize(width: 402, height: 874))
        for large in DecorationSlot.large.items {
            for small in DecorationSlot.small.items {
                let a = layout.decorationFrame(large, imageSize: try #require(FurnitureSprite.image(named: large.rawValue)).size, in: room)
                let b = layout.decorationFrame(small, imageSize: try #require(FurnitureSprite.image(named: small.rawValue)).size, in: room)
                #expect(a.intersection(b).width < b.width * 0.15, "\(large) \(small)")
            }
        }
    }

    @Test("먹을 때는 어느 견종이든 주둥이가 그릇 안에 있다", arguments: ["goldenRetriever", "spitz", "chihuahua", "dachshund"], LifeStage.allCases)
    func eating_putsMouthInBowl(breed: String, stage: LifeStage) {
        let layout = PetRoomLayout(size: CGSize(width: 402, height: 874))
        let sprite = PetImage.assetName(breed: breed, stage: stage, pose: .eat)
        #expect(PetSprite.image(named: sprite) != nil)
        let mouth = PetSprite.mouth(named: sprite)
        let pet = layout.petFrame(.eating, mouth: mouth)
        #expect(layout.bowlFrame.contains(PetRoomLayout.point(mouth, in: pet, isFlipped: true)))
        #expect(mouth.x > 0.6)
    }
}

@Suite("시간대")
struct TimeOfDayTests {
    @Test("시각에 따라 낮, 저녁, 밤으로 나눈다", arguments: [
        (5, TimeOfDay.night), (6, .day), (16, .day), (17, .evening), (19, .evening), (20, .night), (0, .night),
    ])
    func init_mapsHour(hour: Int, expected: TimeOfDay) throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Seoul"))
        let date = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: hour)))
        #expect(TimeOfDay(date: date, calendar: calendar) == expected)
    }
}
