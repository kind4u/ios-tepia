/// 앱 소개를 이 기기에서 이미 봤는지 기억해요.
public protocol IntroStore: Sendable {
    func hasSeenIntro() -> Bool
    func markIntroSeen()
}
