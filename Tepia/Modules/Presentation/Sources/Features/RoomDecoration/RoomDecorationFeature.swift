import ComposableArchitecture
import Domain

private enum RoomDecorationRepositoryKey: DependencyKey {
    static var liveValue: RoomDecorationRepository {
        fatalError("RoomDecorationRepository must be provided via prepareDependencies at app launch.")
    }

    static var testValue: RoomDecorationRepository { UnimplementedRoomDecorationRepository() }

    static var previewValue: RoomDecorationRepository { InMemoryRoomDecorationRepository() }
}

extension DependencyValues {
    public var roomDecorationRepository: RoomDecorationRepository {
        get { self[RoomDecorationRepositoryKey.self] }
        set { self[RoomDecorationRepositoryKey.self] = newValue }
    }
}

@Reducer
public struct RoomDecorationFeature: Sendable {
    @ObservableState
    public struct State: Equatable {
        let catalog: PersonaCatalog
        /// 서버에서 불러온 꾸미기예요. nil이면 아직 불러오지 못한 거예요.
        var saved: RoomDecorationSnapshot?
        var isUnavailable = false
        /// 고르고 있는 모습이에요. 적용한 모습과 같으면 nil이에요.
        private(set) var draft: RoomDecoration?
        var slot: DecorationSlot = .room
        var isSaving = false
        var saveError: String?

        init(catalog: PersonaCatalog, saved: RoomDecorationSnapshot? = nil) {
            self.catalog = catalog
            self.saved = saved
        }

        /// 대화 화면에 보이는 모습이에요. 불러오는 동안에는 nil이에요.
        var applied: RoomDecoration? {
            guard let saved else { return isUnavailable ? .initial : nil }
            return saved.decoration ?? .initial
        }

        var preview: RoomDecoration { draft ?? applied ?? .initial }

        var hasChanges: Bool { draft != nil }

        fileprivate mutating func edit(_ change: (inout RoomDecoration) -> Void) {
            var edited = preview
            change(&edited)
            draft = edited == applied ? nil : edited
            saveError = nil
        }

        fileprivate mutating func discardDraft() {
            draft = nil
            saveError = nil
        }
    }

    public enum Action: BindableAction {
        case binding(BindingAction<State>)
        case task
        case loaded(Result<RoomDecorationSnapshot, any Error>)
        case itemTapped(DecorationItem)
        case clearTapped
        case revertTapped
        case applyTapped
        case saveResponse(Result<RoomDecorationSnapshot, any Error>)
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable {
            /// 전에 없던 아이템이에요. 비우기만 했으면 비어 있어요.
            case applied(newItems: [DecorationItem])
        }
    }

    private enum CancelID { case load }

    @Dependency(\.roomDecorationRepository) var roomDecorationRepository

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding:
                return .none

            case .task:
                guard state.saved == nil else { return .none }
                return .run { send in
                    await send(.loaded(Result { try await roomDecorationRepository.load() }))
                }
                .cancellable(id: CancelID.load, cancelInFlight: true)

            case .loaded(.success(let snapshot)):
                state.saved = snapshot
                state.isUnavailable = false
                return .none

            case .loaded(.failure):
                state.isUnavailable = true
                return .none

            case .itemTapped(let item):
                guard !state.isSaving, state.saved?.ownedItems.contains(item) == true else { return .none }
                state.edit { $0.place(item) }
                return .none

            case .clearTapped:
                let slot = state.slot
                guard !state.isSaving, slot.canBeEmpty else { return .none }
                state.edit { $0.clear(slot) }
                return .none

            case .revertTapped:
                guard !state.isSaving else { return .none }
                state.discardDraft()
                return .none

            case .applyTapped:
                guard !state.isSaving, let draft = state.draft else { return .none }
                state.saveError = nil
                state.isSaving = true
                return .run { send in
                    await send(.saveResponse(Result { try await roomDecorationRepository.save(draft) }))
                }

            case .saveResponse(.success(let snapshot)):
                let previous = state.applied
                state.isSaving = false
                state.saved = snapshot
                state.discardDraft()
                let newItems = DecorationSlot.allCases.compactMap { state.applied?[$0] }.filter { previous?[$0.slot] != $0 }
                return .send(.delegate(.applied(newItems: newItems)))

            case .saveResponse(.failure):
                state.isSaving = false
                state.saveError = "적용하지 못했어요. 잠시 후 다시 시도해 주세요."
                return .none

            case .delegate:
                return .none
            }
        }
    }
}
