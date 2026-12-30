import ComposableArchitecture
import Domain

/// 테피와 지내는 동안의 화면이에요. 하단 탭을 바꿔도 대화와 걸음 기록, 고르던 꾸미기는 그대로 남아요.
@Reducer
public struct MainFeature: Sendable {
    public enum Tab: Hashable, Sendable {
        case chat, walk, decoration, account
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
        @Presents var destination: Destination.State?

        public init(persona: PetPersona, catalog: PersonaCatalog, decoration: RoomDecorationSnapshot? = nil) {
            self.decoration = RoomDecorationFeature.State(catalog: catalog, saved: decoration)
            chat = ChatFeature.State(persona: persona, catalog: catalog)
        }
    }

    public enum Action: BindableAction {
        case binding(BindingAction<State>)
        case chat(ChatFeature.Action)
        case walk(WalkCalendarFeature.Action)
        case decoration(RoomDecorationFeature.Action)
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
        Reduce { state, action in
            switch action {
            case .chat(.delegate(.personaMissing)):
                return .send(.delegate(.personaMissing))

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

            case .binding, .chat, .walk, .decoration, .destination, .delegate:
                return .none
            }
        }
        .ifLet(\.$destination, action: \.destination)
    }
}

extension MainFeature.Destination.State: Equatable {}
