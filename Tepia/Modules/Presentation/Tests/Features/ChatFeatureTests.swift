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
    @Test("앱을 켜면 자리를 잡고, 기분에 맞는 생각을 띄웠다가 지운다")
    func sceneBecameActive_placesPetAndThinks() async {
        let clock = TestClock()
        let store = TestStore(initialState: ChatFeature.State(persona: .default, catalog: .sample)) {
            ChatFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.date.now = now
            $0.chatActivityStore = InMemoryChatActivityStore()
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
        let activity = InMemoryChatActivityStore()
        let store = TestStore(initialState: state) {
            ChatFeature()
        } withDependencies: {
            $0.withRandomNumberGenerator = .thinking
            $0.date.now = now
            $0.chatActivityStore = activity
        }
        store.exhaustivity = .off

        await store.send(.sceneEnteredBackground)
        #expect(store.state.placement?.spot == .back)
        #expect(store.state.thought == nil)
        #expect(activity.lastVisitAt() == now)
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

    @Test("보내고 잠깐 뒤에 말하는 중으로 바뀌고, 답이 오면 사라진다")
    func send_showsTypingAfterDelay() async {
        let clock = TestClock()
        let (replies, reply) = AsyncStream.makeStream(of: Void.self)
        let store = makeStore(input: "안녕", clock: clock) { _, _ in
            for await _ in replies { break }
            return .leakFallback
        }
        store.exhaustivity = .off

        await store.send(.sendTapped)
        #expect(!store.state.isTyping)
        await clock.advance(by: ChatFeature.typingDelay)
        await store.receive(\.typingStarted)
        #expect(store.state.isTyping)

        reply.yield()
        await store.receive(\.sendResponse)
        #expect(!store.state.isTyping)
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

    private nonisolated static let greeting = [
        ReplySegment(id: UUID(90), kind: .narration, text: "꼬리를 흔든다."),
        ReplySegment(id: UUID(91), kind: .dialogue, text: "{호칭} 왔다!"),
        ReplySegment(id: UUID(92), kind: .dialogue, text: "놀자!"),
    ]

    private nonisolated static let catalog = PersonaCatalog(
        temperaments: [Temperament(
            code: "lively", label: "활발함", energy: 5, affection: 4, courage: 4, attitude: "", offTopicReply: "", cooldownReply: "",
            lines: VisitGap.allCases.map { FixedLine(topic: $0.rawValue, segments: greeting) }
                + [FixedLine(topic: "greetingFirst.shelter", segments: [ReplySegment(id: UUID(81), kind: .dialogue, text: "shelter")])]
                + ["room", "duck", "shibaDoll", "desk"].map { topic in
                    FixedLine(topic: topic, segments: [ReplySegment(id: UUID(80), kind: .dialogue, text: topic)])
                }
        )],
        breeds: [], adoptionSources: []
    )!

    private func makeQuietStore(
        messages: [ChatMessage] = [],
        address: Address? = nil,
        source: String? = nil,
        activity: InMemoryChatActivityStore,
        clock: TestClock<Duration> = TestClock()
    ) -> TestStoreOf<ChatFeature> {
        var persona = PetPersona.default
        persona.address = address
        persona.adoptionSourceCode = source
        var state = ChatFeature.State(persona: persona, catalog: Self.catalog, mood: PetMood(value: 80, absenceDelta: 0))
        state.messages = messages
        let store = TestStore(initialState: state) {
            ChatFeature()
        } withDependencies: {
            $0.uuid = .incrementing
            $0.date.now = now
            $0.continuousClock = clock
            $0.withRandomNumberGenerator = .notThinking
            $0.chatActivityStore = activity
            $0.moodRepository = StubMoodRepository(mood: PetMood(value: 80, absenceDelta: 0))
            $0.chatRepository = RecordingChatRepository()
        }
        store.exhaustivity = .off
        return store
    }

    @Test("앱을 켜면 테피가 먼저 반기고, 조각을 하나씩 보여 준다")
    func greeting_revealsOneByOne() async throws {
        let clock = TestClock()
        let activity = InMemoryChatActivityStore()
        let store = makeQuietStore(address: .mom, activity: activity, clock: clock)

        await store.send(.sceneBecameActive)
        let message = try #require(store.state.messages.first)
        #expect(message.segments.map(\.text) == ["꼬리를 흔든다.", "엄마 왔다!", "놀자!"])
        #expect(!message.isBlocked)
        #expect(message.apiContent.stringValue?.contains("엄마 왔다!") == true)
        #expect(activity.lastVisitAt() == now)
        #expect(!store.state.hasConversation)
        #expect(store.state.visibleSegments(of: message).count == 1)

        await clock.advance(by: ChatFeature.revealDelay(after: "꼬리를 흔든다."))
        await store.receive(\.segmentRevealed)
        #expect(store.state.visibleSegments(of: message).count == 2)

        await clock.advance(by: ChatFeature.revealDelay(after: "엄마 왔다!"))
        await store.receive(\.segmentRevealed)
        #expect(store.state.visibleSegments(of: message).count == 3)
        #expect(store.state.revealedCount == nil)
    }

    @Test("호칭을 정하지 않았으면 빈칸 없이 빼고 말한다")
    func greeting_withoutAddress() async {
        let store = makeQuietStore(activity: InMemoryChatActivityStore())
        await store.send(.sceneBecameActive)
        #expect(store.state.messages.first?.segments[1].text == "왔다!")
        await store.skipInFlightEffects(strict: false)
    }

    @Test("처음 만났을 때만 입양한 장소에 맞게 인사하고, 맞는 문구가 없으면 기본 인사를 한다", arguments: [
        ("shelter", nil, "shelter"), ("kennel", nil, "꼬리를 흔든다."), ("shelter", 1.0, "꼬리를 흔든다."),
    ] as [(String, Double?, String)])
    func greeting_dependsOnSource(source: String, hoursAgo: Double?, expected: String) async {
        let activity = InMemoryChatActivityStore(lastVisitAt: hoursAgo.map { now - $0 * 3600 })
        let store = makeQuietStore(source: source, activity: activity)
        await store.send(.sceneBecameActive)
        #expect(store.state.messages.first?.segments.first?.text == expected)
        await store.skipInFlightEffects(strict: false)
    }

    @Test("대화가 있으면 몇 시간 만에 돌아왔을 때만 이어서 반긴다", arguments: [(1.0, 1), (4.0, 2)])
    func greeting_whenConversationExists(hours: Double, expected: Int) async {
        let activity = InMemoryChatActivityStore(lastChatAt: now - 90_000, lastVisitAt: now - hours * 3600)
        let store = makeQuietStore(messages: [ChatMessage(id: UUID(70), role: .user, text: "안녕")], activity: activity)
        await store.send(.sceneBecameActive)
        #expect(store.state.messages.count == expected)
        await store.skipInFlightEffects(strict: false)
    }

    @Test("답하지 않은 인사는 쌓이지 않고 새 인사로 바뀐다")
    func greeting_replacesUnanswered() async {
        let activity = InMemoryChatActivityStore(lastVisitAt: now - 5 * 3600)
        let store = makeQuietStore(messages: [ChatMessage(id: UUID(70), role: .assistant, text: "안녕")], activity: activity)
        await store.send(.sceneBecameActive)
        #expect(store.state.messages.count == 1)
        #expect(store.state.messages.first?.id != UUID(70))
        await store.skipInFlightEffects(strict: false)
    }

    @Test("얼마 만인지 구간을 나눈다", arguments: [
        (2.9, VisitGap.soon), (3, .hours), (23.9, .hours), (24, .day), (47.9, .day), (48, .days),
    ])
    func visitGap(hours: Double, expected: VisitGap) {
        #expect(VisitGap(since: now - hours * 3600, now: now) == expected)
        #expect(VisitGap(since: nil, now: now) == .first)
    }

    @Test("처음 놓은 아이템은 전용, 장난감 순으로 하나만 말하고, 다시 놓으면 생각만 띄운다")
    func roomChanged_reactsOnce() async {
        let activity = InMemoryChatActivityStore()
        let store = makeQuietStore(activity: activity)

        await store.send(.roomChanged([.garden, .desk, .shibaDoll]))
        #expect(store.state.messages.last?.segments.first?.text == "shibaDoll")
        await store.send(.roomChanged([.garden, .desk]))
        #expect(store.state.messages.last?.segments.first?.text == "desk")
        await store.send(.roomChanged([.garden]))
        #expect(store.state.messages.last?.segments.first?.text == "room")
        #expect(activity.reactedItems() == [.shibaDoll, .desk, .garden])

        await store.send(.roomChanged([.desk, .shibaDoll]))
        #expect(store.state.messages.count == 3)
        #expect(store.state.thought == "🎾")
        await store.skipInFlightEffects(strict: false)
    }

    @Test("조각을 보여 주는 중에 말을 걸면 남은 조각을 바로 다 보여 준다")
    func send_whileRevealing_showsAll() async {
        let store = makeQuietStore(activity: InMemoryChatActivityStore())
        await store.send(.sceneBecameActive)
        #expect(store.state.revealedCount == 1)
        await store.send(.binding(.set(\.input, "안녕")))
        await store.send(.sendTapped)
        #expect(store.state.revealedCount == nil)
        await store.skipInFlightEffects(strict: false)
    }

    private func makeStore(
        input: String,
        temperamentCode: String? = nil,
        activity: ChatActivityStore = InMemoryChatActivityStore(),
        clock: TestClock<Duration> = TestClock(),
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
            $0.continuousClock = clock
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
