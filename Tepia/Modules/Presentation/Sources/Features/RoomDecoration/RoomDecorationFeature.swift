import ComposableArchitecture
import Domain

@Reducer
public struct RoomDecorationFeature: Sendable {
    @ObservableState
    public struct State: Equatable {
        let saved: RoomDecorationSnapshot
        let catalog: PersonaCatalog
        var draft: RoomDecoration
        var slot: DecorationSlot = .large
        var isSaving = false
        var saveError: String?

        init(saved: RoomDecorationSnapshot, draft: RoomDecoration, catalog: PersonaCatalog) {
            self.saved = saved
            self.draft = draft
            self.catalog = catalog
        }
    }

    public enum Action: BindableAction {
        case binding(BindingAction<State>)
        case itemTapped(DecorationItem)
        case clearTapped
        case cancelTapped
        case doneTapped
        case saveResponse(Result<RoomDecorationSnapshot, any Error>)
        case delegate(Delegate)

        public enum Delegate {
            case saved(RoomDecorationSnapshot)
        }
    }

    @Dependency(\.roomDecorationRepository) var roomDecorationRepository
    @Dependency(\.dismiss) var dismiss

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding:
                return .none

            case .itemTapped(let item):
                guard state.saved.ownedItems.contains(item) else { return .none }
                state.draft.place(item)
                return .none

            case .clearTapped:
                state.draft.clear(state.slot)
                return .none

            case .cancelTapped:
                return .run { _ in await dismiss() }

            case .doneTapped:
                state.saveError = nil
                state.isSaving = true
                return .run { [draft = state.draft] send in
                    await send(.saveResponse(Result { try await roomDecorationRepository.save(draft) }))
                }

            case .saveResponse(.success(let snapshot)):
                state.isSaving = false
                return .run { send in
                    await send(.delegate(.saved(snapshot)))
                    await dismiss()
                }

            case .saveResponse(.failure):
                state.isSaving = false
                state.saveError = "저장하지 못했어요. 잠시 후 다시 시도해 주세요."
                return .none

            case .delegate:
                return .none
            }
        }
    }
}
