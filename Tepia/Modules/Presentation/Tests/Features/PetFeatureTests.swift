import ComposableArchitecture
import Core
import Domain
import Foundation
import Testing
@testable import Presentation

@Suite("테피 탭")
@MainActor
struct PetFeatureTests {
    private static let metAt = Date(timeIntervalSince1970: 1_797_000_000)

    @Test("도감을 한 번 불러오면 만난 견종 수를 세고 다시 불러오지 않는다")
    func task_loadsMetBreedsOnce() async {
        let store = TestStore(initialState: PetFeature.State(persona: .default, catalog: .sample)) {
            PetFeature()
        } withDependencies: {
            $0.personaRepository = InMemoryPersonaRepository(metBreeds: [
                MetBreed(code: "shiba", firstMetAt: Self.metAt), MetBreed(code: "removed", firstMetAt: Self.metAt),
            ])
        }

        await store.send(.task)
        await store.receive(\.metBreedsLoaded.success) {
            $0.metBreeds = ["shiba": Self.metAt, "removed": Self.metAt]
        }
        #expect(store.state.metCount == 1)
        #expect(store.state.breeds.last?.code == "shiba")
        await store.send(.task)
    }

    @Test("도감을 불러오지 못하면 다시 시도할 수 있다")
    func metBreedsFailure_canRetry() async {
        let store = TestStore(initialState: PetFeature.State(persona: .default, catalog: .sample)) {
            PetFeature()
        } withDependencies: {
            $0.personaRepository = InMemoryPersonaRepository()
        }

        await store.send(.metBreedsLoaded(.failure(ClaudeError.unexpectedResponse))) { $0.isBreedBookUnavailable = true }
        await store.send(.task) { $0.isBreedBookUnavailable = false }
        await store.receive(\.metBreedsLoaded.success) { $0.metBreeds = [:] }
    }

    @Test("바꾼 것이 있고 이름이 비어 있지 않을 때만 저장할 수 있다")
    func editor_canSave() {
        var state = ProfileEditorFeature.State(persona: .default, catalog: .sample)
        #expect(!state.canSave)
        state.draft.name += " "
        #expect(!state.canSave)
        state.draft.address = .mom
        #expect(state.canSave)
        state.draft.name = "  "
        #expect(!state.canSave)
    }

    @Test("정보를 저장하면 화면을 닫고, 대화도 새 정보로 처음부터 시작한다")
    func save_updatesChatAndResetsConversation() async {
        var state = MainFeature.State(persona: .default, catalog: .sample)
        state.tab = .pet
        state.chat.messages = [ChatMessage(role: .user, text: "안녕")]
        state.chat.isSending = true
        let store = TestStore(initialState: state) { MainFeature() } withDependencies: {
            $0.personaRepository = InMemoryPersonaRepository()
            $0.chatRepository = InMemoryChatRepository()
        }
        store.exhaustivity = .off

        await store.send(.pet(.editTapped))
        await store.send(.pet(.editor(.presented(.binding(.set(\.draft.name, "보리"))))))
        await store.send(.pet(.editor(.presented(.saveTapped))))
        await store.receive(\.chat.personaEdited)
        await store.receive(\.pet.editor.dismiss)
        #expect(store.state.pet.persona.name == "보리")
        #expect(store.state.chat.persona.name == "보리")
        #expect(store.state.chat.messages.isEmpty)
        #expect(!store.state.chat.isSending)
        #expect(store.state.pet.editor == nil)
    }

    @Test("대화 화면에서 새로 받은 테피 정보가 테피 탭에도 보인다")
    func personaRefreshed_updatesPet() async {
        let store = TestStore(initialState: MainFeature.State(persona: .default, catalog: .sample)) { MainFeature() }
        let grown = PetPersona(name: "초코", ageMonths: 27)

        await store.send(.chat(.personaRefreshed(grown))) {
            $0.chat.persona = grown
            $0.pet.persona = grown
        }
    }
}
