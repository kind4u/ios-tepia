import ComposableArchitecture
import Core
import Domain
import Testing
@testable import Presentation

@Suite("방 꾸미기")
@MainActor
struct RoomDecorationFeatureTests {
    @Test("불러오는 동안에는 비워 두고, 꾸민 적이 없거나 불러오지 못하면 기본 모습을 보여 준다")
    func applied_fallsBackToInitial() async {
        let store = TestStore(initialState: RoomDecorationFeature.State(catalog: .sample)) {
            RoomDecorationFeature()
        } withDependencies: {
            $0.roomDecorationRepository = InMemoryRoomDecorationRepository()
        }
        #expect(store.state.applied == nil)

        await store.send(.loaded(.failure(ClaudeError.refused))) { $0.isUnavailable = true }
        #expect(store.state.applied == .initial)

        await store.send(.task)
        await store.receive(\.loaded.success) {
            $0.saved = RoomDecorationSnapshot()
            $0.isUnavailable = false
        }
        #expect(store.state.applied == .initial)
    }

    @Test("고른 모습은 미리보기에만 보이고, 적용한 모습과 같아지거나 되돌리면 바꾼 것이 없다")
    func edit_changesOnlyPreview() async {
        let store = makeStore(applied: RoomDecoration([.study, .desk, .plant]))
        store.exhaustivity = .off

        await store.send(.itemTapped(.garden))
        await store.send(.itemTapped(.fabricSofa))
        #expect(store.state.preview == RoomDecoration([.garden, .fabricSofa, .plant]))
        #expect(store.state.applied == RoomDecoration([.study, .desk, .plant]))
        #expect(store.state.hasChanges)

        await store.send(.itemTapped(.study))
        await store.send(.itemTapped(.desk))
        #expect(!store.state.hasChanges)

        await store.send(.itemTapped(.fabricSofa))
        await store.send(.revertTapped)
        #expect(!store.state.hasChanges)
        #expect(store.state.preview == store.state.applied)
    }

    @Test("비우기는 보고 있는 자리만 비우고, 방은 비울 수 없다")
    func clear_onlyCurrentSlot() async {
        let store = makeStore(applied: RoomDecoration([.study, .desk, .plant]))
        store.exhaustivity = .off

        await store.send(.clearTapped)
        #expect(!store.state.hasChanges)

        await store.send(.binding(.set(\.slot, .large)))
        await store.send(.clearTapped)
        #expect(store.state.preview == RoomDecoration([.study, .plant]))
    }

    @Test("보유한 아이템만 놓을 수 있다", arguments: [DecorationItem.sledSofa, .cozy])
    func itemTapped_whenNotOwned_doesNothing(item: DecorationItem) async {
        await makeStore(applied: .initial).send(.itemTapped(item))
    }

    @Test("적용하면 저장한 모습으로 바뀐다")
    func apply_savesDraft() async {
        let store = makeStore(applied: .initial) {
            $0.roomDecorationRepository = InMemoryRoomDecorationRepository(snapshot: RoomDecorationSnapshot(ownedItems: Self.owned))
        }
        store.exhaustivity = .off

        await store.send(.itemTapped(.garden))
        await store.send(.applyTapped) { $0.isSaving = true }
        await store.receive(\.saveResponse.success) { $0.isSaving = false }
        await store.receive(\.delegate.applied, [.garden])
        #expect(store.state.applied == RoomDecoration([.garden, .desk, .plant]))
        #expect(!store.state.hasChanges)
    }

    @Test("적용하지 못하면 고른 모습을 그대로 두고 오류를 보여 준다")
    func apply_whenFailed_keepsDraft() async {
        let store = makeStore(applied: .initial) { $0.roomDecorationRepository = FailingRepository() }
        store.exhaustivity = .off

        await store.send(.itemTapped(.garden))
        await store.send(.applyTapped)
        await store.receive(\.saveResponse.failure) {
            $0.isSaving = false
            $0.saveError = "적용하지 못했어요. 잠시 후 다시 시도해 주세요."
        }
        #expect(store.state.preview.room == .garden)
        #expect(store.state.applied == .initial)
    }

    private nonisolated static let owned: Set<DecorationItem> = [.study, .garden, .desk, .plant, .fabricSofa]

    private func makeStore(
        applied: RoomDecoration,
        dependencies: (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<RoomDecorationFeature> {
        TestStore(initialState: RoomDecorationFeature.State(
            catalog: .sample, saved: RoomDecorationSnapshot(decoration: applied, ownedItems: Self.owned)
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
