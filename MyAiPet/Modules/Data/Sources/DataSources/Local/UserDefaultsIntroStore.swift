import Domain
import Foundation

public struct UserDefaultsIntroStore: IntroStore {
    private static let key = "hasSeenIntro"

    public init() {}

    public func hasSeenIntro() -> Bool {
        UserDefaults.standard.bool(forKey: Self.key)
    }

    public func markIntroSeen() {
        UserDefaults.standard.set(true, forKey: Self.key)
    }
}
