import DesignSystem
import Domain
import SwiftUI

/// 방 → 러그 → 가구 → 사료그릇 → 테피 → 간식·장난감 순서로 겹쳐요. 먹을 때 주둥이가 그릇 위로 보여야 해서 테피가 그릇보다 앞이에요.
struct PetRoom: View {
    static let stageBottom: CGFloat = 0.54

    let breedCode: String?
    let stage: LifeStage
    var time: TimeOfDay = .day
    var bowl: BowlLevel = .full
    /// 자리가 정해지기 전에는 nil이고, 방만 보여요.
    var placement: PetPlacement?
    var thought: String?
    /// 불러오기 전에는 nil이고, 가구 없이 기본 방만 보여요.
    var decoration: RoomDecoration?

    private var room: RoomTemplate { decoration?.room ?? .study }

    var body: some View {
        GeometryReader { proxy in
            let layout = PetRoomLayout(size: proxy.size)
            let bowlFrame = layout.bowlFrame

            ZStack {
                background(room.image, size: proxy.size)
                if let window = room.windowOverlay(at: time) {
                    background(window, size: proxy.size)
                }

                ForEach([DecorationSlot.rug, .large, .small]) { slot in
                    furniture(decoration?[slot], layout: layout)
                }

                SceneSprite.foodBowl(bowl)
                    .resizable()
                    .interpolation(.none)
                    .frame(width: bowlFrame.width, height: bowlFrame.height)
                    .position(x: bowlFrame.midX, y: bowlFrame.midY)

                if let placement {
                    let sprite = spriteName(placement)
                    let pet = layout.petFrame(placement, mouth: PetSprite.mouth(named: sprite))

                    PetImage(breedCode: breedCode ?? "", stage: stage, pose: placement.pose)
                        .scaleEffect(x: placement.isFlipped ? -1 : 1)
                        .frame(width: pet.width, height: pet.height)
                        .position(x: pet.midX, y: pet.midY)
                        .id(placement)
                        .transition(.opacity)
                }

                furniture(decoration?[.toy], layout: layout)

                lighting

                if let placement, let thought, placement.pose != .eat {
                    let sprite = spriteName(placement)
                    let pet = layout.petFrame(placement, mouth: PetSprite.mouth(named: sprite))
                    let head = PetRoomLayout.point(PetSprite.headTop(named: sprite), in: pet, isFlipped: placement.isFlipped)
                    let opensRight = head.x < proxy.size.width / 2
                    Color.clear
                        .frame(width: 0, height: 0)
                        .overlay(alignment: opensRight ? .bottomLeading : .bottomTrailing) {
                            ThoughtBubble(text: thought, tail: opensRight ? .leading : .trailing)
                        }
                        .position(x: head.x, y: head.y - 3)
                        .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.3), value: placement)
            .animation(.easeInOut(duration: 0.3), value: thought)
            .animation(.easeInOut(duration: 0.6), value: time)
            .animation(.easeInOut(duration: 0.25), value: decoration)
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func furniture(_ item: DecorationItem?, layout: PetRoomLayout) -> some View {
        if let item, let image = FurnitureSprite.image(named: item.rawValue) {
            let frame = layout.decorationFrame(item, imageSize: image.size, in: room)
            Image(uiImage: image)
                .resizable()
                .interpolation(item.isFinelyDrawn ? .high : .none)
                .frame(width: frame.width, height: frame.height)
                .position(x: frame.midX, y: frame.midY)
                .id(item)
                .transition(.opacity)
        }
    }

    /// 창 밖이 어두운데 방 안만 대낮처럼 밝지 않게, 시간대에 맞는 색을 옅게 입혀요.
    private var lighting: some View {
        let tint: Color = switch time {
        case .day: .white
        case .evening: Color(red: 1, green: 0.93, blue: 0.86)
        case .night: Color(red: 0.68, green: 0.7, blue: 0.86)
        }
        return tint.blendMode(.multiply)
    }

    private func background(_ image: Image, size: CGSize) -> some View {
        image
            .resizable()
            .interpolation(.none)
            .scaledToFill()
            .frame(width: size.width, height: size.height)
            .clipped()
    }

    private func spriteName(_ placement: PetPlacement) -> String {
        PetImage.assetName(breed: breedCode ?? "", stage: stage, pose: placement.pose)
    }
}

#Preview("서기") {
    PetRoom(
        breedCode: "goldenRetriever", stage: .puppy,
        placement: PetPlacement(spot: .center, pose: .stand, isFlipped: false), thought: "❤️"
    )
    .ignoresSafeArea()
}

#Preview("엎드리기") {
    PetRoom(
        breedCode: "goldenRetriever", stage: .adult, bowl: .empty,
        placement: PetPlacement(spot: .right, pose: .lie, isFlipped: true), thought: "🍖",
        decoration: RoomDecoration([.cozy, .sledSofa, .snowTable, .cloudRug, .shibaDoll])
    )
    .ignoresSafeArea()
}

#Preview("먹기") {
    PetRoom(breedCode: "goldenRetriever", stage: .adult, placement: .eating, decoration: RoomDecoration([.garden]))
        .ignoresSafeArea()
}
