import Foundation

/// 이 기기에서 지금 테피와 지낸 기록이에요. 대화 상황 프롬프트, 먼저 건네는 인사, 이후 알림 예약의 기준으로 써요.
public protocol ChatActivityStore: Sendable {
    func lastChatAt() -> Date?
    func setLastChatAt(_ date: Date)
    /// 대화하지 않았어도 앱에 마지막으로 있던 시각이에요.
    func lastVisitAt() -> Date?
    func setLastVisitAt(_ date: Date)
    /// 테피가 이미 소감을 말한 아이템이에요.
    func reactedItems() -> Set<DecorationItem>
    func addReactedItem(_ item: DecorationItem)
    /// 새 테피를 입양하면 처음 만난 사이로 돌아가요.
    func reset()
}
