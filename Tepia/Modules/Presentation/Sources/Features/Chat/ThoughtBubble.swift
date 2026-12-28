import SwiftUI

/// 말풍선과 구분되도록 꼬리 대신 작은 동그라미 두 개가 머리로 이어져요.
struct ThoughtBubble: View {
    let text: String
    let tail: HorizontalAlignment

    private static let ink = Color(red: 0.36, green: 0.22, blue: 0.13)

    var body: some View {
        VStack(alignment: tail, spacing: 2) {
            Text(text)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Self.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background { bubble(Capsule()) }
            bubble(Circle())
                .frame(width: 9, height: 9)
                .padding(.horizontal, 12)
            bubble(Circle())
                .frame(width: 5, height: 5)
                .padding(.horizontal, 7)
        }
        .fixedSize()
    }

    private func bubble(_ shape: some InsettableShape) -> some View {
        shape
            .fill(.white)
            .strokeBorder(Self.ink, lineWidth: 1.5)
    }
}

#Preview {
    ThoughtBubble(text: "기분 좋다!", tail: .leading)
        .padding()
        .background(.brown)
}
