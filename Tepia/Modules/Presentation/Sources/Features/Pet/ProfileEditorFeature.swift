import ComposableArchitecture
import Domain

@Reducer
public struct ProfileEditorFeature: Sendable {
    @ObservableState
    public struct State: Equatable {
        let catalog: PersonaCatalog
        let original: PetPersona
        var draft: PetPersona
        var isSaving = false
        var saveError: String?

        init(persona: PetPersona, catalog: PersonaCatalog) {
            original = persona
            draft = persona
            self.catalog = catalog
        }

        var temperament: Temperament { catalog.temperament(for: draft) }

        var trimmedName: String {
            draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        var canSave: Bool {
            var trimmed = draft
            trimmed.name = trimmedName
            return !trimmedName.isEmpty && trimmed != original
        }
    }

    public enum Action: BindableAction {
        case binding(BindingAction<State>)
        case saveTapped
        case saveResponse(Result<PetPersona, any Error>)
        case delegate(Delegate)

        public enum Delegate {
            case saved(PetPersona)
        }
    }

    @Dependency(\.personaRepository) var personaRepository
    @Dependency(\.dismiss) var dismiss

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding:
                return .none

            case .saveTapped:
                state.draft.name = state.trimmedName
                state.saveError = nil
                state.isSaving = true
                return .run { [draft = state.draft] send in
                    await send(.saveResponse(Result { try await personaRepository.save(draft) }))
                }

            case .saveResponse(.success(let saved)):
                state.isSaving = false
                return .run { send in
                    await send(.delegate(.saved(saved)))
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
