import ComposableArchitecture
import Testing
@testable import Presentation

@Suite("앱 소개")
@MainActor
struct IntroFeatureTests {
    @Test("다음을 누르면 한 쪽씩 넘어가고, 마지막 쪽에서는 소개를 마친다")
    func next_advancesThenFinishes() async {
        let store = TestStore(initialState: IntroFeature.State()) {
            IntroFeature()
        }

        for page in IntroPage.allCases.dropFirst() {
            await store.send(.nextTapped) { $0.page = page }
        }
        await store.send(.nextTapped)
        await store.receive(\.delegate.finished)
    }
}
