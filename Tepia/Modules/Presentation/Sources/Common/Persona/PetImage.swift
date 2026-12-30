import DesignSystem
import Domain
import SwiftUI

public enum PetPose: String, CaseIterable, Sendable {
    case stand, lie, eat
}

/// 이미지가 아직 없는 견종(앱보다 서버에 먼저 추가된 견종 등)은 발바닥 아이콘으로 대신해요.
struct PetImage: View {
    let breedCode: String
    let stage: LifeStage
    var pose: PetPose = .stand
    /// 아직 만나지 못한 견종이면 윤곽만 보여 줘요.
    var isSilhouette = false

    var body: some View {
        if let image = PetSprite.image(named: Self.assetName(breed: breedCode, stage: stage, pose: pose)) {
            Image(uiImage: image)
                .renderingMode(isSilhouette ? .template : .original)
                .resizable()
                .interpolation(.none)
                .scaledToFit()
                .accessibilityHidden(true)
        } else {
            Image(systemName: "pawprint.fill")
                .resizable()
                .scaledToFit()
                .padding(16)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
    }

    static func assetName(breed: String, stage: LifeStage, pose: PetPose) -> String {
        "\(breed)_\(stage.rawValue)_\(pose.rawValue)"
    }
}
