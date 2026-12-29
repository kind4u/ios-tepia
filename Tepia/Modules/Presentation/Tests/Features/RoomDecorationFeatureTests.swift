import ComposableArchitecture
import Domain
import Testing
@testable import Presentation

@Suite("방 꾸미기")
@MainActor
struct RoomDecorationFeatureTests {
    @Test("같은 자리의 아이템은 바뀌고, 비우기는 보고 있는 자리만 비운다")
    func itemTapped_replacesSlot() async {
        let store = makeStore(draft: RoomDecoration([.desk, .plant]))

        await store.send(.itemTapped(.fabricSofa)) { $0.draft = RoomDecoration([.fabricSofa, .plant]) }
        await store.send(.clearTapped) { $0.draft = RoomDecoration([.plant]) }
    }

    @Test("보유한 아이템만 놓을 수 있다")
    func itemTapped_whenLocked_doesNothing() async {
        let store = makeStore(draft: RoomDecoration(), ownedItems: [.shibaDoll])

        await store.send(.itemTapped(.sledSofa))
        await store.send(.itemTapped(.shibaDoll)) { $0.draft = RoomDecoration([.shibaDoll]) }
    }

    @Test("저장하면 저장한 모습을 알리고 닫는다")
    func done_savesDraft() async {
        let dismissed = LockIsolated(false)
        let store = makeStore(draft: RoomDecoration([.duck])) {
            $0.roomDecorationRepository = InMemoryRoomDecorationRepository()
            $0.dismiss = DismissEffect { dismissed.setValue(true) }
        }

        await store.send(.doneTapped) { $0.isSaving = true }
        await store.receive(\.saveResponse.success) { $0.isSaving = false }
        await store.receive(\.delegate)
        #expect(dismissed.value)
    }

    @Test("저장에 실패하면 고른 모습을 그대로 두고 오류를 보여 준다")
    func done_whenFailed_keepsDraft() async {
        let store = makeStore(draft: RoomDecoration([.duck])) { $0.roomDecorationRepository = FailingRepository() }

        await store.send(.doneTapped) { $0.isSaving = true }
        await store.receive(\.saveResponse.failure) {
            $0.isSaving = false
            $0.saveError = "저장하지 못했어요. 잠시 후 다시 시도해 주세요."
        }
    }

    private func makeStore(
        draft: RoomDecoration,
        ownedItems: Set<DecorationItem> = [.fabricSofa],
        dependencies: (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<RoomDecorationFeature> {
        TestStore(initialState: RoomDecorationFeature.State(
            saved: RoomDecorationSnapshot(ownedItems: ownedItems), draft: draft, catalog: .sample
        )) {
            RoomDecorationFeature()
        } withDependencies: {
            dependencies(&$0)
        }
    }
}

private struct FailingRepository: RoomDecorationRepository {
    func load() async throws -> RoomDecorationSnapshot { throw ClaudeError.refused }
    func save(_ decoration: RoomDecoration) async throws -> RoomDecorationSnapshot { throw ClaudeError.refused }
}
