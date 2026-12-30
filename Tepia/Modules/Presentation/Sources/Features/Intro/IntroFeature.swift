import ComposableArchitecture

enum IntroPage: Int, CaseIterable, Identifiable {
    case welcome, walk, places, candidates, promise, growth, rebirth

    var id: Self { self }

    var next: IntroPage? { IntroPage(rawValue: rawValue + 1) }

    var title: String {
        switch self {
        case .welcome: "테피아에 오신 걸 환영해요"
        case .walk: "함께 걸어요"
        case .places: "어디서 데려올지 골라요"
        case .candidates: "마음이 가는 테피를 만나요"
        case .promise: "입양은 신중하게 정해 주세요"
        case .growth: "나이를 먹으며 자라요"
        case .rebirth: "이별 대신 환생이 있어요"
        }
    }

    var message: String {
        switch self {
        case .welcome: "테피는 대화하고 함께 걸으며 교감을 쌓는 AI 반려동물이에요."
        case .walk: "산책하듯 걸어 보세요. 하루하루의 걸음이 캘린더에 차곡차곡 쌓여요."
        case .places: "가정집, 테피 보호센터, 테피샵, 전문 켄넬마다 만날 수 있는 테피의 수와 나이, 희귀 테피가 나올 확률이 달라요."
        case .candidates: "견종과 성격, 나이가 저마다 다른 테피들이 기다려요. 다시 뽑을 수 없으니 천천히 살펴보고 한 마리를 골라 주세요."
        case .promise: "한 번 데려온 테피는 오래 함께할 가족이에요. 파양은 가볍게 정할 일이 아니고, 테피 보호센터에서 데려온 테피는 파양할 수 없어요."
        case .growth: "아기 강아지로 만난 테피도 나이를 먹으면 청년, 어른, 노견으로 성장해요. 나이에 따라 달라지는 모습을 곁에서 지켜봐 주세요."
        case .rebirth: "테피는 이틀마다 3개월씩 자라고, 12살이 되면 환생할 수 있어요. 같은 테피로 다시 키우면 함께한 기억이 이어지고, 새로운 테피를 입양하면 기억은 사라져요."
        }
    }
}

@Reducer
public struct IntroFeature: Sendable {
    @ObservableState
    public struct State: Equatable {
        var page: IntroPage = .welcome

        public init() {}
    }

    public enum Action: BindableAction {
        case binding(BindingAction<State>)
        case nextTapped
        case skipTapped
        case delegate(Delegate)

        @CasePathable
        public enum Delegate {
            case finished
        }
    }

    public init() {}

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .nextTapped:
                guard let next = state.page.next else { return .send(.delegate(.finished)) }
                state.page = next
                return .none

            case .skipTapped:
                return .send(.delegate(.finished))

            case .binding, .delegate:
                return .none
            }
        }
    }
}
