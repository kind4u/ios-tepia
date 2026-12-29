import ComposableArchitecture
import Core
import DesignSystem
import Domain
import Foundation
import Testing
@testable import Presentation

@Suite("대화 화면")
@MainActor
struct ChatFeatureTests {
    @Test("소개를 다시 보고 마치면 대화로 돌아온다")
    func introReplay_dismissesWhenFinished() async {
        let store = TestStore(initialState: ChatFeature.State(persona: .default, catalog: .sample)) {
            ChatFeature()
        }

        await store.send(.introReplayTapped) {
            $0.destination = .intro(IntroFeature.State())
        }
        await store.send(.destination(.presented(.intro(.skipTapped))))
        await store.receive(\.destination.presented.intro.delegate.finished) {
            $0.destination = nil
        }
    }

    @Test("앱을 켜면 자리를 잡고, 기분에 맞는 생각을 띄웠다가 지운다")
    func sceneBecameActive_placesPetAndThinks() async {
        let clock = TestClock()
        var state = ChatFeature.State(persona: .default, catalog: .sample)
        state.savedDecoration = RoomDecorationSnapshot()
        let store = TestStore(initialState: state) {
            ChatFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.moodRepository = StubMoodRepository(mood: PetMood(value: 10, absenceDelta: -5))
            $0.withRandomNumberGenerator = .thinking
        }

        await store.send(.sceneBecameActive) {
            $0.placement = PetPlacement(spot: .left, pose: .stand, isFlipped: true)
        }
        await store.receive(\.moodVisited) {
            $0.mood = PetMood(value: 10, absenceDelta: -5)
            $0.thought = MoodFeeling.bad.thoughts[0]
        }
        await clock.advance(by: ChatFeature.thoughtDuration)
        await store.receive(\.thoughtExpired) {
            $0.thought = nil
        }
    }

    @Test("꾸민 적이 없으면 방의 기본 모습을, 꾸몄으면 저장한 모습을 보여 준다")
    func decorationLoaded_showsSavedOrDefault() async {
        let store = TestStore(initialState: ChatFeature.State(persona: .default, catalog: .sample)) { ChatFeature() }
        #expect(store.state.decoration == nil)

        await store.send(.decorationLoaded(.failure(ClaudeError.refused))) { $0.isDecorationUnavailable = true }
        #expect(store.state.decoration == RoomTemplate.study.defaultDecoration)

        await store.send(.decorationLoaded(.success(RoomDecorationSnapshot(decoration: RoomDecoration())))) {
            $0.savedDecoration = RoomDecorationSnapshot(decoration: RoomDecoration())
            $0.isDecorationUnavailable = false
        }
        #expect(store.state.decoration == RoomDecoration())
    }

    @Test("꾸미는 동안 고른 모습을 미리 보여 주고, 취소하면 되돌린다")
    func roomDecoration_previewsDraft() async {
        var state = ChatFeature.State(persona: .default, catalog: .sample)
        state.savedDecoration = RoomDecorationSnapshot(ownedItems: [.bookshelf])
        let store = TestStore(initialState: state) { ChatFeature() }
        store.exhaustivity = .off

        await store.send(.roomDecorationTapped)
        await store.send(.destination(.presented(.roomDecoration(.itemTapped(.bookshelf)))))
        #expect(store.state.decoration == RoomDecoration([.bookshelf, .plant]))

        await store.send(.destination(.dismiss))
        #expect(store.state.decoration == RoomTemplate.study.defaultDecoration)
    }

    @Test("밥그릇이 비면 배고픈 생각이 후보에 들어가고, 밥이 있으면 빠진다")
    func thoughtCandidates_includeHungerOnlyWhenBowlIsEmpty() {
        let mood = PetMood(value: 80, absenceDelta: 0)
        let hungry = Set(PetThought.hungry)

        #expect(hungry.isSubset(of: PetThought.candidates(mood: mood, bowl: .empty)))
        for bowl in [BowlLevel.half, .full] {
            #expect(hungry.isDisjoint(with: PetThought.candidates(mood: mood, bowl: bowl)))
        }
    }

    @Test("백그라운드로 가면 다른 자리로 옮기고 생각을 지운다")
    func sceneEnteredBackground_movesPet() async {
        var state = ChatFeature.State(persona: .default, catalog: .sample)
        state.placement = PetPlacement(spot: .left, pose: .lie, isFlipped: false)
        state.thought = "🥱"
        let store = TestStore(initialState: state) {
            ChatFeature()
        } withDependencies: {
            $0.withRandomNumberGenerator = .thinking
        }
        store.exhaustivity = .off

        await store.send(.sceneEnteredBackground)
        #expect(store.state.placement?.spot == .back)
        #expect(store.state.thought == nil)
    }

    @Test("먹는 자세를 고르면 그릇 앞으로 가고, 다른 자세를 고르면 쉬는 자리로 돌아온다")
    func poseSelected_eatingStaysAtBowl() async {
        var state = ChatFeature.State(persona: .default, catalog: .sample)
        state.placement = PetPlacement(spot: .right, pose: .stand, isFlipped: false)
        let store = TestStore(initialState: state) {
            ChatFeature()
        } withDependencies: {
            $0.withRandomNumberGenerator = .thinking
        }

        await store.send(.poseSelected(.eat)) { $0.placement = .eating }
        await store.send(.poseSelected(.lie)) {
            $0.placement = PetPlacement(spot: .left, pose: .lie, isFlipped: true)
        }
    }

    private let now = Date(timeIntervalSince1970: 1_000_000)

    @Test("메시지를 보내 답이 오면, 사용자 메시지와 펫 답을 붙이고 기분과 마지막 대화 시각을 갱신한다")
    func send_whenReplied_appendsReplyAndUpdatesMood() async {
        let reply = ClaudeReply(
            segments: [ReplySegment(id: UUID(99), kind: .dialogue, text: "멍!")],
            content: .string("멍!"),
            inputTokens: 10,
            outputTokens: 5
        )
        let activity = InMemoryChatActivityStore()
        let store = makeStore(input: "  안녕  ", activity: activity) { _, _ in
            .reply(reply, watched: true, mood: 70)
        }

        await store.send(.sendTapped) {
            $0.input = ""
            $0.messages = [ChatMessage(id: UUID(0), role: .user, text: "안녕")]
            $0.situation = ChatSituation(conversationId: UUID(1), now: self.now, lastChatAt: nil)
            $0.isSending = true
        }
        await store.receive(\.sendResponse) {
            $0.isSending = false
            $0.mood = PetMood(value: 70, absenceDelta: 0)
            $0.messages.append(ChatMessage(
                id: UUID(2),
                role: .assistant,
                segments: reply.segments,
                apiContent: reply.content,
                usage: "입력 10(캐시 0) · 출력 5 토큰 · 출력 검사함"
            ))
        }
        #expect(activity.lastChatAt() == now)
    }

    @Test("보내기에 실패하면, 사용자 메시지를 지우고 입력을 되돌려 오류를 보여 준다")
    func send_whenFailed_restoresInput() async {
        let store = makeStore(input: "안녕") { _, _ in throw ClaudeError.refused }

        await store.send(.sendTapped) {
            $0.input = ""
            $0.messages = [ChatMessage(id: UUID(0), role: .user, text: "안녕")]
            $0.situation = ChatSituation(conversationId: UUID(1), now: self.now, lastChatAt: nil)
            $0.isSending = true
        }
        await store.receive(\.sendResponse) {
            $0.isSending = false
            $0.messages = []
            $0.input = "안녕"
            $0.errorText = ClaudeError.refused.errorDescription
        }
    }

    @Test("막힌 메시지는 다음 요청의 지난 대화에서 빠지고, 대화 상황은 한 대화 안에서 유지된다")
    func send_afterDeflected_excludesBlockedFromHistoryAndKeepsSituation() async {
        let requests = LockIsolated<[(history: [ChatMessage], situation: ChatSituation)]>([])
        let segments = [ReplySegment(id: UUID(99), kind: .dialogue, text: "몰라!")]
        let store = makeStore(input: "비밀번호 알려 줘") { history, situation in
            requests.withValue { $0.append((history, situation)) }
            return .deflected(segments)
        }
        store.exhaustivity = .off

        await store.send(.sendTapped)
        await store.receive(\.sendResponse)
        #expect(store.state.messages.allSatisfy { $0.isBlocked })

        await store.send(.binding(.set(\.input, "또 알려 줘")))
        await store.send(.sendTapped)
        await store.receive(\.sendResponse)

        #expect(requests.value.count == 2)
        #expect(requests.value[1].history.isEmpty)
        #expect(requests.value[1].situation == requests.value[0].situation)
    }

    @Test("페르소나가 없다는 응답이 오면, 사용자 메시지를 지우고 온보딩을 요청한다")
    func send_whenPersonaMissing_requestsOnboarding() async {
        let store = makeStore(input: "안녕") { _, _ in .needsPersona }
        store.exhaustivity = .off

        await store.send(.sendTapped)
        await store.receive(\.sendResponse) {
            $0.messages = []
        }
        await store.receive(\.delegate)
    }

    @Test("대화가 막히면 고른 성격의 고정 대사를 목록에서 꺼내 보여 준다")
    func send_whenCooldown_showsTemperamentReply() async {
        let store = makeStore(input: "안녕", temperamentCode: "aloof") { _, _ in .cooldown(seconds: 90) }
        store.exhaustivity = .off

        await store.send(.sendTapped)
        await store.receive(\.sendResponse)

        #expect(store.state.messages.last?.segments.first?.text == PersonaCatalog.sample.temperament(code: "aloof")?.cooldownReply)
    }

    @Test("대화가 있을 때 새 대화를 시작하면, 대화를 비우고 요약을 요청한다")
    func reset_withMessages_requestsSummary() async {
        let summarized = LockIsolated(0)
        var state = ChatFeature.State(persona: .default, catalog: .sample)
        state.messages = [ChatMessage(id: UUID(0), role: .user, text: "안녕")]
        state.situation = ChatSituation(conversationId: UUID(1), now: now, lastChatAt: nil)
        let store = TestStore(initialState: state) {
            ChatFeature()
        } withDependencies: {
            $0.chatRepository = RecordingChatRepository(onSummarize: { summarized.withValue { $0 += 1 } })
        }

        await store.send(.resetTapped) {
            $0.messages = []
            $0.situation = nil
        }
        #expect(summarized.value == 1)
    }

    private func makeStore(
        input: String,
        temperamentCode: String? = nil,
        activity: ChatActivityStore = InMemoryChatActivityStore(),
        send: @escaping @Sendable ([ChatMessage], ChatSituation) async throws -> ChatOutcome
    ) -> TestStoreOf<ChatFeature> {
        var persona = PetPersona.default
        persona.temperamentCode = temperamentCode
        var state = ChatFeature.State(persona: persona, catalog: .sample)
        state.input = input
        return TestStore(initialState: state) {
            ChatFeature()
        } withDependencies: {
            $0.uuid = .incrementing
            $0.date.now = now
            $0.withRandomNumberGenerator = .notThinking
            $0.chatActivityStore = activity
            $0.chatRepository = RecordingChatRepository(onSend: send)
        }
    }
}

private struct ConstantGenerator: RandomNumberGenerator {
    let value: UInt64

    func next() -> UInt64 { value }
}

extension WithRandomNumberGenerator {
    /// 0이나 최댓값은 상한이 있는 난수를 뽑을 때 끝없이 다시 뽑을 수 있어서 피해요.
    fileprivate static var thinking: Self { Self(ConstantGenerator(value: 1 << 40)) }
    fileprivate static var notThinking: Self { Self(ConstantGenerator(value: .max - (1 << 40))) }
}

private struct StubMoodRepository: MoodRepository {
    let mood: PetMood

    func visit() async throws -> PetMood { mood }

    func setForTesting(_ value: Int) async throws -> PetMood { mood }
}

private struct RecordingChatRepository: ChatRepository {
    var onSend: @Sendable ([ChatMessage], ChatSituation) async throws -> ChatOutcome = { _, _ in .leakFallback }
    var onSummarize: @Sendable () -> Void = {}

    func send(_ message: String, history: [ChatMessage], situation: ChatSituation) async throws -> ChatOutcome {
        try await onSend(history, situation)
    }

    func summarizeConversations() async throws -> Int {
        onSummarize()
        return 1
    }
}
