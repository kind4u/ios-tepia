import ComposableArchitecture
import DesignSystem
import Domain
import SwiftUI

struct AccountView: View {
    let store: StoreOf<MainFeature>

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("로그인", value: "준비 중")
                    LabeledContent("버전", value: Self.version)
                }
                #if DEBUG
                DevToolsSection(store: store, chat: store.scope(state: \.chat, action: \.chat))
                #endif
            }
            .navigationTitle("계정")
        }
    }

    private static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "-"
    }
}

#if DEBUG
private struct DevToolsSection: View {
    let store: StoreOf<MainFeature>
    @Bindable var chat: StoreOf<ChatFeature>

    var body: some View {
        Section("개발 도구") {
            Button("입력 검사 테스트", systemImage: "checklist") { store.send(.guardTestTapped) }
            Button("소개 다시 보기", systemImage: "sparkles") { store.send(.introReplayTapped) }
        }
        Section("개발 도구 · 방") {
            Picker("시간대", selection: $chat.timeOverride) {
                Text("지금 시각").tag(TimeOfDay?.none)
                ForEach(TimeOfDay.allCases, id: \.self) { Text($0.rawValue).tag(TimeOfDay?.some($0)) }
            }
            Picker("밥그릇", selection: $chat.bowl) {
                ForEach(BowlLevel.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            Picker("자세", selection: Binding(
                get: { chat.placement?.pose ?? .stand },
                set: { chat.send(.poseSelected($0)) }
            )) {
                ForEach(PetPose.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            Button("자리 옮기기", systemImage: "arrow.left.and.right") { showInChat(.petMoveTapped) }
            Button("생각 풍선 띄우기", systemImage: "bubble") { showInChat(.thoughtPreviewTapped) }
        }
    }

    private func showInChat(_ action: ChatFeature.Action) {
        chat.send(action)
        store.send(.binding(.set(\.tab, .chat)))
    }
}
#endif
