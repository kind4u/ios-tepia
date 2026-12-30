import ComposableArchitecture
import Domain
import Testing
@testable import Presentation

@Suite("하단 탭")
@MainActor
struct MainFeatureTests {
    @Test("소개를 다시 보고 마치면 보던 탭으로 돌아온다")
    func introReplay_dismissesWhenFinished() async {
        let store = makeStore()

        await store.send(.binding(.set(\.tab, .account))) { $0.tab = .account }
        await store.send(.introReplayTapped) { $0.destination = .intro(IntroFeature.State()) }
        await store.send(.destination(.presented(.intro(.skipTapped))))
        await store.receive(\.destination.presented.intro.delegate.finished) { $0.destination = nil }
    }

    @Test("개발 도구에서 바꾼 기분이 대화 화면에 보인다")
    func moodChanged_updatesChat() async {
        let store = makeStore()
        let mood = PetMood(value: 12, absenceDelta: 0)

        await store.send(.guardTestTapped) {
            $0.destination = .guardTest(GuardTestFeature.State(persona: .default, mood: nil))
        }
        await store.send(.destination(.presented(.guardTest(.delegate(.moodChanged(mood)))))) { $0.chat.mood = mood }
    }

    @Test("대화 중 테피가 없다는 응답이 오면 온보딩을 요청한다")
    func personaMissing_isForwarded() async {
        let store = makeStore()

        await store.send(.chat(.delegate(.personaMissing)))
        await store.receive(\.delegate)
    }

    private func makeStore() -> TestStoreOf<MainFeature> {
        TestStore(initialState: MainFeature.State(persona: .default, catalog: .sample)) { MainFeature() }
    }
}
