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

    @Test("새로 적용한 아이템은 대화 탭으로 돌아왔을 때 알린다")
    func applied_reactsWhenBackToChat() async {
        let store = roomStore(decoration: RoomDecoration([.study, .desk, .duck]))

        await store.send(.decoration(.delegate(.applied(newItems: [.duck, .rope]))))
        #expect(store.state.chat.toy == .duck)
        await store.send(.binding(.set(\.tab, .walk)))
        #expect(store.state.unseenItems == [.duck, .rope])
        await store.send(.binding(.set(\.tab, .chat)))
        await store.receive(\.chat.roomChanged, [.duck])
        #expect(store.state.unseenItems.isEmpty)
        await store.skipInFlightEffects(strict: false)
    }

    @Test("답을 기다리거나 보여 주는 중이면 끝난 뒤에 알린다")
    func applied_waitsForReply() async {
        let store = roomStore(decoration: RoomDecoration([.study, .duck])) {
            $0.chat.messages = [ChatMessage(role: .assistant, segments: [
                ReplySegment(kind: .dialogue, text: "하나"), ReplySegment(kind: .dialogue, text: "둘"),
            ], apiContent: .null)]
            $0.chat.revealedCount = 1
        }

        await store.send(.decoration(.delegate(.applied(newItems: [.duck]))))
        await store.send(.binding(.set(\.tab, .chat)))
        #expect(store.state.unseenItems == [.duck])
        await store.send(.chat(.segmentRevealed))
        await store.receive(\.chat.roomChanged, [.duck])
        await store.skipInFlightEffects(strict: false)
    }

    private func roomStore(
        decoration: RoomDecoration,
        prepare: (inout MainFeature.State) -> Void = { _ in }
    ) -> TestStoreOf<MainFeature> {
        var state = MainFeature.State(
            persona: .default, catalog: .sample, decoration: RoomDecorationSnapshot(decoration: decoration)
        )
        state.tab = .decoration
        prepare(&state)
        let store = TestStore(initialState: state) { MainFeature() } withDependencies: {
            $0.chatActivityStore = InMemoryChatActivityStore(reactedItems: [.duck])
            $0.continuousClock = ImmediateClock()
        }
        store.exhaustivity = .off
        return store
    }

    private func makeStore() -> TestStoreOf<MainFeature> {
        TestStore(initialState: MainFeature.State(persona: .default, catalog: .sample)) { MainFeature() }
    }
}
