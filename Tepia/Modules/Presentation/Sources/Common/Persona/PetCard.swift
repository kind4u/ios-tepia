import DesignSystem
import SwiftUI

extension View {
    /// 테피 탭의 카드 바탕이에요. 희귀 견종 카드는 진주색으로 빛나요.
    func petCard(isRare: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16)
        return background {
            if isRare {
                PearlBackground()
            } else {
                Brand.surface
            }
        }
        .clipShape(shape)
        .overlay {
            shape.strokeBorder(
                isRare ? AnyShapeStyle(Brand.rare) : AnyShapeStyle(Brand.primary.opacity(0.35)),
                lineWidth: isRare ? 1.5 : 1
            )
        }
        .contentShape(shape)
    }
}
