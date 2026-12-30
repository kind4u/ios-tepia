import ComposableArchitecture
import Domain

/// 테피와 지내는 동안의 화면이에요. 하단 탭을 바꿔도 대화와 걸음 기록, 고르던 꾸미기는 그대로 남아요.
@Reducer
public struct MainFeature: Sendable {
    public enum Tab: Hashable, Sendable {
        case chat, walk, decoration, pet, account
    }

    @Reducer
    public enum Destination {
        case guardTest(GuardTestFeature)
        case intro(IntroFeature)
    }

    @ObservableState
    public struct State: Equatable {
        var tab = Tab.chat
        var chat: ChatFeature.State
        var walk = WalkCalendarFeature.State()
        var decoration: RoomDecorationFeature.State
        var pet: PetFeature.State
        /// 적용한 뒤 테피가 아직 보지 못한 아이템이에요.
        var unseenItems: [DecorationItem] = []
        @Presents var destination: Destination.State?

        public init(persona: PetPersona, catalog: PersonaCatalog, decoration: RoomDecorationSnapshot? = nil) {
            self.decoration = RoomDecorationFeature.State(catalog: catalog, saved: decoration)
            pet = PetFeature.State(persona: persona, catalog: catalog)
            chat = ChatFeature.State(persona: persona, catalog: catalog)
            chat.toy = self.decoration.applied?[.toy]
        }
    }

    public enum Action: BindableAction {
        case binding(BindingAction<State>)
        case chat(ChatFeature.Action)
        case walk(WalkCalendarFeature.Action)
        case decoration(RoomDecorationFeature.Action)
        case pet(PetFeature.Action)
        case guardTestTapped
        case introReplayTapped
        case destination(PresentationAction<Destination.Action>)
        case delegate(Delegate)

        public enum Delegate {
            case personaMissing
        }
    }

    public init() {}

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Scope(state: \.chat, action: \.chat) { ChatFeature() }
        Scope(state: \.walk, action: \.walk) { WalkCalendarFeature() }
        Scope(state: \.decoration, action: \.decoration) { RoomDecorationFeature() }
        Scope(state: \.pet, action: \.pet) { PetFeature() }
        Reduce { state, action in
            switch action {
            case .chat(.delegate(.personaMissing)):
                return .send(.delegate(.personaMissing))

            case .chat(.personaRefreshed(let persona)):
                state.pet.persona = persona
                return .none

            case .pet(.delegate(.personaEdited(let persona))):
                return .send(.chat(.personaEdited(persona)))

            case .decoration(.delegate(.applied(let newItems))):
                state.unseenItems += newItems
                state.chat.toy = state.decoration.applied?[.toy]
                return .none

            case .decoration(.loaded):
                state.chat.toy = state.decoration.applied?[.toy]
                return .none

            case .binding(\.tab), .chat(.sendResponse), .chat(.segmentRevealed), .chat(.sceneBecameActive):
                return showRoom(&state)

            case .guardTestTapped:
                state.destination = .guardTest(GuardTestFeature.State(persona: state.chat.persona, mood: state.chat.mood))
                return .none

            case .introReplayTapped:
                state.destination = .intro(IntroFeature.State())
                return .none

            case .destination(.presented(.intro(.delegate(.finished)))):
                state.destination = nil
                return .none

            case .destination(.presented(.guardTest(.delegate(.moodChanged(let mood))))):
                state.chat.mood = mood
                return .none

            case .destination(.presented(.guardTest(.delegate(.adoptionReset)))):
                state.destination = nil
                return .send(.delegate(.personaMissing))

            case .binding, .chat, .walk, .decoration, .pet, .destination, .delegate:
                return .none
            }
        }
        .ifLet(\.$destination, action: \.destination)
    }

    /// 대화 탭으로 돌아왔을 때 알려요. 답을 기다리거나 보여 주는 중이면 끝난 뒤에 알려요.
    private func showRoom(_ state: inout State) -> Effect<Action> {
        guard state.tab == .chat, !state.chat.isSending, state.chat.revealedCount == nil, !state.unseenItems.isEmpty else { return .none }
        let items = DecorationSlot.allCases
            .compactMap { state.decoration.applied?[$0] }
            .filter(state.unseenItems.contains)
        state.unseenItems = []
        return items.isEmpty ? .none : .send(.chat(.roomChanged(items)))
    }
}

extension MainFeature.Destination.State: Equatable {}
