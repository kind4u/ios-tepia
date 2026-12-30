import Domain
import Foundation

public struct UserDefaultsChatActivityStore: ChatActivityStore {
    private enum Key: String, CaseIterable {
        case lastChatAt, lastVisitAt, reactedItems
    }

    public init() {}

    public func lastChatAt() -> Date? { date(.lastChatAt) }

    public func setLastChatAt(_ date: Date) { set(date, .lastChatAt) }

    public func lastVisitAt() -> Date? { date(.lastVisitAt) }

    public func setLastVisitAt(_ date: Date) { set(date, .lastVisitAt) }

    public func reactedItems() -> Set<DecorationItem> {
        let codes = UserDefaults.standard.stringArray(forKey: Key.reactedItems.rawValue) ?? []
        return Set(codes.compactMap(DecorationItem.init(rawValue:)))
    }

    public func addReactedItem(_ item: DecorationItem) {
        set(reactedItems().union([item]).map(\.rawValue).sorted(), .reactedItems)
    }

    public func reset() {
        for key in Key.allCases { UserDefaults.standard.removeObject(forKey: key.rawValue) }
    }

    private func date(_ key: Key) -> Date? { UserDefaults.standard.object(forKey: key.rawValue) as? Date }

    private func set(_ value: Any, _ key: Key) { UserDefaults.standard.set(value, forKey: key.rawValue) }
}
