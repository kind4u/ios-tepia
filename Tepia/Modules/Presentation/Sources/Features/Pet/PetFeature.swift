import ComposableArchitecture
import Domain
import Foundation

@Reducer
public struct PetFeature: Sendable {
    @ObservableState
    public struct State: Equatable {
        var persona: PetPersona
        let catalog: PersonaCatalog
        /// 견종마다 처음 만난 시각이에요. 아직 불러오지 못했으면 nil이에요.
        var metBreeds: [String: Date]?
        var isBreedBookUnavailable = false
        var isBreedBookPresented = false
        @Presents var editor: ProfileEditorFeature.State?

        init(persona: PetPersona, catalog: PersonaCatalog) {
            self.persona = persona
            self.catalog = catalog
        }

        /// 희귀 견종은 뒤에 모아요.
        var breeds: [Breed] { catalog.breeds.filter { !$0.isRare } + catalog.breeds.filter(\.isRare) }

        var metCount: Int? {
            metBreeds.map { met in catalog.breeds.count { met[$0.code] != nil } }
        }
    }

    public enum Action: BindableAction {
        case binding(BindingAction<State>)
        case task
        case metBreedsLoaded(Result<[MetBreed], any Error>)
        case editTapped
        case breedBookTapped
        case editor(PresentationAction<ProfileEditorFeature.Action>)
        case delegate(Delegate)

        public enum Delegate {
            case personaEdited(PetPersona)
        }
    }

    @Dependency(\.personaRepository) var personaRepository

    public init() {}

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .task:
                guard state.metBreeds == nil else { return .none }
                state.isBreedBookUnavailable = false
                return .run { send in
                    await send(.metBreedsLoaded(Result { try await personaRepository.loadMetBreeds() }))
                }

            case .metBreedsLoaded(.success(let breeds)):
                state.metBreeds = Dictionary(breeds.map { ($0.code, $0.firstMetAt) }, uniquingKeysWith: min)
                state.isBreedBookUnavailable = false
                return .none

            case .metBreedsLoaded(.failure):
                state.isBreedBookUnavailable = true
                return .none

            case .editTapped:
                state.editor = ProfileEditorFeature.State(persona: state.persona, catalog: state.catalog)
                return .none

            case .breedBookTapped:
                state.isBreedBookPresented = true
                return .none

            case .editor(.presented(.delegate(.saved(let persona)))):
                state.persona = persona
                return .send(.delegate(.personaEdited(persona)))

            case .binding, .editor, .delegate:
                return .none
            }
        }
        .ifLet(\.$editor, action: \.editor) { ProfileEditorFeature() }
    }
}
