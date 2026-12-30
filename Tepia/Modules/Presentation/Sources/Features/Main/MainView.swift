import ComposableArchitecture
import SwiftUI

struct MainView: View {
    @Bindable var store: StoreOf<MainFeature>
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView(selection: $store.tab) {
            Tab("대화", systemImage: "bubble.left.fill", value: MainFeature.Tab.chat) {
                ChatView(store: store.scope(state: \.chat, action: \.chat), decoration: store.decoration.applied)
            }
            Tab("산책", systemImage: "figure.walk", value: MainFeature.Tab.walk) {
                WalkCalendarView(store: store.scope(state: \.walk, action: \.walk))
            }
            Tab("꾸미기", systemImage: "sofa.fill", value: MainFeature.Tab.decoration) {
                RoomDecorationView(store: store.scope(state: \.decoration, action: \.decoration))
            }
            Tab("테피", systemImage: "pawprint.fill", value: MainFeature.Tab.pet) {
                PetView(store: store.scope(state: \.pet, action: \.pet), mood: store.chat.mood)
            }
            Tab("계정", systemImage: "person.crop.circle", value: MainFeature.Tab.account) {
                AccountView(store: store)
            }
        }
        // 탭을 바꿀 때마다 다시 접속한 것으로 치지 않도록, 대화 탭이 아닌 여기서 앱이 켜진 것을 알려요.
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            store.send(.decoration(.task))
            await store.send(.chat(.sceneBecameActive)).finish()
        }
        .onChange(of: scenePhase) {
            if scenePhase == .background { store.send(.chat(.sceneEnteredBackground)) }
        }
        .sheet(item: $store.scope(state: \.destination?.guardTest, action: \.destination.guardTest)) { store in
            GuardTestView(store: store)
        }
        .fullScreenCover(item: $store.scope(state: \.destination?.intro, action: \.destination.intro)) { store in
            IntroView(store: store)
        }
    }
}

#Preview {
    MainView(store: Store(initialState: MainFeature.State(persona: .default, catalog: .sample)) {
        MainFeature()
    })
}
