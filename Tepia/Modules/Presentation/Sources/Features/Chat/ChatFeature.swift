import ComposableArchitecture
import Core
import DesignSystem
import Domain
import Foundation

private enum ChatRepositoryKey: DependencyKey {
    static var liveValue: ChatRepository {
        fatalError("ChatRepository must be provided via prepareDependencies at app launch.")
    }

    static var testValue: ChatRepository { UnimplementedChatRepository() }

    static var previewValue: ChatRepository { InMemoryChatRepository() }
}

private enum ChatActivityStoreKey: DependencyKey {
    static var liveValue: ChatActivityStore {
        fatalError("ChatActivityStore must be provided via prepareDependencies at app launch.")
    }

    static var testValue: ChatActivityStore { UnimplementedChatActivityStore() }

    static var previewValue: ChatActivityStore { InMemoryChatActivityStore() }
}

private enum MoodRepositoryKey: DependencyKey {
    static var liveValue: MoodRepository {
        fatalError("MoodRepository must be provided via prepareDependencies at app launch.")
    }

    static var testValue: MoodRepository { UnimplementedMoodRepository() }

    static var previewValue: MoodRepository { InMemoryMoodRepository() }
}

extension DependencyValues {
    public var chatRepository: ChatRepository {
        get { self[ChatRepositoryKey.self] }
        set { self[ChatRepositoryKey.self] = newValue }
    }

    public var chatActivityStore: ChatActivityStore {
        get { self[ChatActivityStoreKey.self] }
        set { self[ChatActivityStoreKey.self] = newValue }
    }

    public var moodRepository: MoodRepository {
        get { self[MoodRepositoryKey.self] }
        set { self[MoodRepositoryKey.self] = newValue }
    }
}

@Reducer
public struct ChatFeature: Sendable {
    @Reducer
    public enum Destination {
        case profileEditor(ProfileEditorFeature)
    }

    @ObservableState
    public struct State: Equatable {
        var persona: PetPersona
        let catalog: PersonaCatalog
        var mood: PetMood?
        var messages: [ChatMessage] = []
        /// 마지막 메시지의 조각을 하나씩 보여 주는 동안, 지금까지 보여 준 개수예요. 다 보여 줬으면 nil이에요.
        var revealedCount: Int?
        /// 지금 방에 놓인 장난감이에요.
        var toy: DecorationItem?
        var input = ""
        var isSending = false
        /// 메시지를 보내고 잠깐 뒤부터 답이 올 때까지 말하는 중으로 보여 줘요.
        var isTyping = false
        var errorText: String?
        var situation: ChatSituation?
        /// 개발 도구에서 고른 시간대예요. nil이면 지금 시각을 따라요.
        var timeOverride: TimeOfDay?
        var bowl: BowlLevel = .full
        var placement: PetPlacement?
        var thought: String?
        @Presents var destination: Destination.State?

        public init(persona: PetPersona, catalog: PersonaCatalog, mood: PetMood? = nil) {
            self.persona = persona
            self.catalog = catalog
            self.mood = mood
        }

        var temperament: Temperament { catalog.temperament(for: persona) }

        /// 테피가 먼저 말을 걸기만 한 것은 아직 대화가 아니에요.
        var hasConversation: Bool { messages.contains { $0.role == .user } }

        func visibleSegments(of message: ChatMessage) -> [ReplySegment] {
            guard let revealedCount, message.id == messages.last?.id else { return message.segments }
            return Array(message.segments.prefix(revealedCount))
        }

        var canSend: Bool {
            !isSending && !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    public enum Action: BindableAction {
        case binding(BindingAction<State>)
        case sceneBecameActive
        case sceneEnteredBackground
        case thoughtExpired
        case typingStarted
        case segmentRevealed
        /// 새로 놓은 아이템이 있는 방으로 돌아왔어요.
        case roomChanged([DecorationItem])
        case moodVisited(PetMood)
        case personaRefreshed(PetPersona)
        case sendTapped
        case sendResponse(userMessageID: UUID, text: String, Result<ChatOutcome, any Error>)
        case resetTapped
        case profileEditTapped
        case petMoveTapped
        case poseSelected(PetPose)
        case thoughtPreviewTapped
        case destination(PresentationAction<Destination.Action>)
        case delegate(Delegate)

        public enum Delegate {
            case personaMissing
        }
    }

    @Dependency(\.chatRepository) var chatRepository
    @Dependency(\.chatActivityStore) var chatActivityStore
    @Dependency(\.moodRepository) var moodRepository
    @Dependency(\.personaRepository) var personaRepository
    @Dependency(\.date.now) var now
    @Dependency(\.uuid) var uuid
    @Dependency(\.continuousClock) var clock
    @Dependency(\.withRandomNumberGenerator) var withRandomNumberGenerator

    private enum CancelID { case thought, reveal, typing }

    static let thoughtChance = 0.8
    static let thoughtDuration: Duration = .seconds(5)

    static let typingDelay: Duration = .milliseconds(800)

    /// 앞 조각을 읽을 만큼 기다렸다가 다음 조각을 보여 줘요.
    static func revealDelay(after text: String) -> Duration {
        .milliseconds(min(max(500 + text.count * 50, 900), 2200))
    }

    public init() {}

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding:
                return .none

            case .sceneBecameActive:
                if state.placement == nil { movePet(&state) }
                let greeting = greet(&state)
                let hasGrown = state.persona.nextGrowthAt.map { $0 <= now } ?? false
                return .merge(
                    greeting,
                    .run { send in
                        do {
                            await send(.moodVisited(try await moodRepository.visit()))
                        } catch {
                            #if DEBUG
                            print("mood visit 실패: \(error)")
                            #endif
                        }
                    },
                    hasGrown ? .run { send in
                        if let persona = try? await personaRepository.load().persona {
                            await send(.personaRefreshed(persona))
                        }
                    } : .none
                )

            case .sceneEnteredBackground:
                // 화면이 안 보이는 동안 옮겨야 돌아왔을 때 순간이동하는 모습이 보이지 않아요.
                movePet(&state)
                state.thought = nil
                chatActivityStore.setLastVisitAt(now)
                return .merge(.cancel(id: CancelID.thought), revealAll(&state))

            case .moodVisited(let mood):
                state.mood = mood
                return thinkSometimes(&state)

            case .thoughtExpired:
                state.thought = nil
                return .none

            case .typingStarted:
                state.isTyping = true
                return .none

            case .segmentRevealed:
                guard let count = state.revealedCount, let total = state.messages.last?.segments.count else { return .none }
                state.revealedCount = count + 1 < total ? count + 1 : nil
                return .none

            case .roomChanged(let items):
                return react(to: items, state: &state)

            case .personaRefreshed(let persona):
                state.persona = persona
                return .none

            case .sendTapped:
                return send(&state)

            case let .sendResponse(userMessageID, text, result):
                state.isSending = false
                state.isTyping = false
                return .merge(
                    .cancel(id: CancelID.typing),
                    handle(result, userMessageID: userMessageID, text: text, state: &state)
                )

            case .resetTapped:
                return resetConversation(&state)

            case .profileEditTapped:
                state.destination = .profileEditor(ProfileEditorFeature.State(persona: state.persona, catalog: state.catalog))
                return .none

            case .petMoveTapped:
                movePet(&state)
                return .none

            case .poseSelected(let pose):
                guard pose != .eat else {
                    state.placement = .eating
                    return .none
                }
                if state.placement?.spot == .foodBowl { movePet(&state) }
                state.placement?.pose = pose
                return .none

            case .thoughtPreviewTapped:
                return think(&state)

            case .destination(.presented(.profileEditor(.delegate(.saved(let persona))))):
                guard persona != state.persona else { return .none }
                state.persona = persona
                return resetConversation(&state)

            case .destination, .delegate:
                return .none
            }
        }
        .ifLet(\.$destination, action: \.destination)
    }

    private func movePet(_ state: inout State) {
        let previous = state.placement?.spot
        state.placement = withRandomNumberGenerator { PetPlacement.random(avoiding: previous, using: &$0) }
    }

    private func thinkSometimes(_ state: inout State) -> Effect<Action> {
        let isThinking = withRandomNumberGenerator { Double.random(in: 0..<1, using: &$0) < Self.thoughtChance }
        return isThinking ? think(&state) : .none
    }

    private func think(_ state: inout State) -> Effect<Action> {
        guard let mood = state.mood else { return .none }
        let candidates = PetThought.candidates(mood: mood, bowl: state.bowl, toy: state.toy)
        return show(withRandomNumberGenerator { candidates.randomElement(using: &$0) }, state: &state)
    }

    private func show(_ thought: String?, state: inout State) -> Effect<Action> {
        state.thought = thought
        return .run { send in
            try await clock.sleep(for: Self.thoughtDuration)
            await send(.thoughtExpired)
        }
        .cancellable(id: CancelID.thought, cancelInFlight: true)
    }

    /// 대화가 없으면 늘 먼저 반기고, 있으면 몇 시간 만에 돌아왔을 때만 이어서 반겨요.
    private func greet(_ state: inout State) -> Effect<Action> {
        let last = [chatActivityStore.lastChatAt(), chatActivityStore.lastVisitAt()].compactMap(\.self).max()
        chatActivityStore.setLastVisitAt(now)
        let gap = VisitGap(since: last, now: now)
        // 화면이 잠깐 가려지면 띄우던 효과가 취소돼서, 남은 조각을 한 번에 보여 줘요.
        let revealed = revealAll(&state)
        guard !state.isSending, state.messages.isEmpty || gap != .soon,
              let message = greeting(gap, state: state)
        else { return revealed }
        if !state.hasConversation { state.messages = [] }
        return append(message, to: &state)
    }

    /// 처음 만났을 때는 입양한 장소에 맞는 인사를 먼저 골라요.
    private func greeting(_ gap: VisitGap, state: State) -> ChatMessage? {
        if gap == .first, let source = state.persona.adoptionSourceCode,
           let message = fixedMessage(topic: "\(gap.rawValue).\(source)", state: state) {
            return message
        }
        return fixedMessage(topic: gap.rawValue, state: state)
    }

    private func react(to items: [DecorationItem], state: inout State) -> Effect<Action> {
        let reacted = chatActivityStore.reactedItems()
        let order: [DecorationSlot] = [.toy, .small, .large, .rug, .room]
        let sorted = order.flatMap { slot in items.filter { $0.slot == slot } }
        let fresh = sorted.filter { !reacted.contains($0) }
        guard let item = fresh.first(where: { $0.requiredBreedCode != nil }) ?? fresh.first,
              let message = fixedMessage(topic: item.slot == .room ? "room" : item.rawValue, state: state)
        else { return sorted.first.map { show(PetThought.about($0), state: &state) } ?? .none }
        chatActivityStore.addReactedItem(item)
        return append(message, to: &state)
    }

    /// 서버와 Claude가 테피의 지난 답과 똑같이 읽도록, 답변 형식 그대로 담아 보내요.
    private func fixedMessage(topic: String, state: State) -> ChatMessage? {
        let lines = state.temperament.lines.filter { $0.topic == topic }
        guard let line = withRandomNumberGenerator({ lines.randomElement(using: &$0) }) else { return nil }
        let address = state.persona.address.map { "\($0.label) " } ?? ""
        let segments = line.segments.map {
            ReplySegment(id: uuid(), kind: $0.kind, text: $0.text.replacingOccurrences(of: "{호칭} ", with: address))
        }
        let content = JSONValue.object([
            "segments": .array(segments.map { .object(["type": .string($0.kind.rawValue), "text": .string($0.text)]) }),
            "told_stories": .array([]),
        ])
        return ChatMessage(id: uuid(), role: .assistant, segments: segments, apiContent: .string(content.compactPrinted))
    }

    private func append(_ message: ChatMessage, to state: inout State) -> Effect<Action> {
        state.messages.append(message)
        guard message.segments.count > 1 else { return revealAll(&state) }
        state.revealedCount = 1
        return .run { send in
            for segment in message.segments.dropLast() {
                try await clock.sleep(for: Self.revealDelay(after: segment.text))
                await send(.segmentRevealed)
            }
        }
        .cancellable(id: CancelID.reveal, cancelInFlight: true)
    }

    private func revealAll(_ state: inout State) -> Effect<Action> {
        state.revealedCount = nil
        return .cancel(id: CancelID.reveal)
    }

    /// 첫 메시지를 입력하는 동안 방금 대화의 요약이 끝나도록 미리 요청. 실패하면 첫 메시지에서 서버가 다시 요약
    private func resetConversation(_ state: inout State) -> Effect<Action> {
        let hadConversation = state.hasConversation
        let revealed = revealAll(&state)
        state.messages = []
        state.errorText = nil
        state.situation = nil
        guard hadConversation else { return revealed }
        return .merge(revealed, .run { _ in
            _ = try? await chatRepository.summarizeConversations()
        })
    }

    private func send(_ state: inout State) -> Effect<Action> {
        let text = state.input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !state.isSending else { return .none }

        state.input = ""
        state.errorText = nil
        let revealed = revealAll(&state)

        let userMessage = ChatMessage(id: uuid(), role: .user, text: text)
        let history = state.messages.filter { !$0.isBlocked }
        state.messages.append(userMessage)
        let sentAt = now
        let situation = state.situation
            ?? ChatSituation(conversationId: uuid(), now: sentAt, lastChatAt: chatActivityStore.lastChatAt())
        state.situation = situation
        state.isSending = true

        let typing = Effect<Action>.run { send in
            try await clock.sleep(for: Self.typingDelay)
            await send(.typingStarted)
        }
        .cancellable(id: CancelID.typing, cancelInFlight: true)

        return .merge(revealed, typing, .run { send in
            chatActivityStore.setLastChatAt(sentAt)
            let result = await Result { try await chatRepository.send(text, history: history, situation: situation) }
            await send(.sendResponse(userMessageID: userMessage.id, text: text, result))
        })
    }

    private func handle(
        _ result: Result<ChatOutcome, any Error>,
        userMessageID: UUID,
        text: String,
        state: inout State
    ) -> Effect<Action> {
        let outcome: ChatOutcome
        switch result {
        case .success(let value):
            outcome = value
        case .failure(let error):
            state.messages.removeAll { $0.id == userMessageID }
            state.input = text
            state.errorText = error.localizedDescription
            return .none
        }

        func markBlocked() {
            if let index = state.messages.firstIndex(where: { $0.id == userMessageID }) {
                state.messages[index].isBlocked = true
            }
        }

        func appendFixedReply(_ text: String, usage: String) {
            state.messages.append(ChatMessage(id: uuid(), role: .assistant, text: text, usage: usage, isBlocked: true))
        }

        switch outcome {
        case .reply(let reply, let watched, let newMood):
            if let newMood {
                state.mood = PetMood(value: newMood, absenceDelta: 0)
            }
            let reveal = append(ChatMessage(
                id: uuid(),
                role: .assistant,
                segments: reply.segments,
                apiContent: reply.content,
                usage: "입력 \(reply.inputTokens)(캐시 \(reply.cachedInputTokens)) · 출력 \(reply.outputTokens) 토큰" + (watched ? " · 출력 검사함" : "")
            ), to: &state)
            return newMood == nil ? reveal : .merge(reveal, thinkSometimes(&state))
        case .deflected(let segments):
            markBlocked()
            return append(ChatMessage(
                id: uuid(),
                role: .assistant,
                segments: segments,
                apiContent: .string(segments.map(\.text).joined(separator: "\n")),
                usage: "주제 밖 질문이라 모르는 척 답하도록 했어요",
                isBlocked: true
            ), to: &state)
        case .offTopicFallback(let leaked):
            markBlocked()
            appendFixedReply(
                state.temperament.offTopicReply,
                usage: leaked
                    ? "주제 밖 질문 · 답변에 요청한 정보가 섞여서 기본 문구로 바꿨어요"
                    : "주제 밖 질문 · 답변 생성에 실패해서 기본 문구를 보여 줘요"
            )
        case .leakFallback:
            markBlocked()
            appendFixedReply(state.temperament.offTopicReply, usage: "답변에 요청한 정보가 섞여서 기본 문구로 바꿨어요")
        case .needsPersona:
            state.messages.removeAll { $0.id == userMessageID }
            return .send(.delegate(.personaMissing))
        case .cooldown(let seconds):
            markBlocked()
            appendFixedReply(
                state.temperament.cooldownReply,
                usage: "막힌 메시지가 많아서 \(max(1, Int((Double(seconds) / 60).rounded(.up))))분 동안 답하지 않아요"
            )
        }
        return .none
    }
}

extension ChatFeature.Destination.State: Equatable {}
