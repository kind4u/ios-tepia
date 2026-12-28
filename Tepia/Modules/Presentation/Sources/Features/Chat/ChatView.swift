import ComposableArchitecture
import DesignSystem
import Domain
import SwiftUI

struct ChatView: View {
    @Bindable var store: StoreOf<ChatFeature>
    @Environment(\.scenePhase) private var scenePhase
    @FocusState private var isInputFocused: Bool
    @State private var sceneHeight: CGFloat = 0
    @State private var topInset: CGFloat = 0
    @State private var inputBarHeight: CGFloat = 0

    private static let listID = "messages"
    private static let fadeHeight: CGFloat = 20

    private var maxLift: CGFloat { sceneHeight * 0.11 }

    private var sceneLift: CGFloat { isInputFocused ? maxLift : 0 }

    /// 목록 높이가 키보드와 따로 바뀌면 말풍선이 출렁여서, 목록은 늘 방이 올라갔을 때의 자리에서 시작하고 커튼만 움직여요.
    private var listTop: CGFloat { max(0, sceneHeight * PetRoom.stageBottom - maxLift - topInset) }

    private var curtainGap: CGFloat { maxLift - sceneLift }

    var body: some View {
        VStack(spacing: 0) {
            header
                .frame(height: listTop, alignment: .top)
            conversation
                .safeAreaInset(edge: .bottom, spacing: 0) { inputBarEraser }
                .compositingGroup()
                .mask { curtainEdgeFade }
                .background {
                    Color.black.opacity(0.4)
                        .padding(.top, curtainGap)
                        .ignoresSafeArea(edges: [.horizontal, .bottom])
                }
                .overlay(alignment: .bottom) {
                    inputBar
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { inputBarHeight = $0 }
                }
        }
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { topInset = $0 }
        .background {
            TimelineView(.everyMinute) { context in
                PetRoom(
                    breedCode: store.persona.breedCode,
                    stage: store.persona.stage,
                    room: store.room,
                    time: store.timeOverride ?? TimeOfDay(date: context.date),
                    bowl: store.bowl,
                    placement: store.placement,
                    thought: store.thought
                )
            }
                .offset(y: -sceneLift)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { sceneHeight = $0 }
                .ignoresSafeArea()
                .onTapGesture { isInputFocused = false }
        }
        .animation(.easeOut(duration: 0.25), value: isInputFocused)
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            await store.send(.sceneBecameActive).finish()
        }
        .onChange(of: scenePhase) {
            if scenePhase == .background { store.send(.sceneEnteredBackground) }
        }
        .sheet(item: $store.scope(state: \.destination?.profileEditor, action: \.destination.profileEditor)) { store in
            ProfileEditorView(store: store)
        }
        .sheet(item: $store.scope(state: \.destination?.guardTest, action: \.destination.guardTest)) { store in
            GuardTestView(store: store)
        }
        .sheet(item: $store.scope(state: \.destination?.walkCalendar, action: \.destination.walkCalendar)) { store in
            WalkCalendarView(store: store)
        }
        .fullScreenCover(item: $store.scope(state: \.destination?.intro, action: \.destination.intro)) { store in
            IntroView(store: store)
        }
    }

    private var header: some View {
        VStack(spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("🐶 \(store.persona.safeName) · \(store.persona.ageDescription)")
                        .font(.headline)
                    Text(headerDetail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()

                Button("걸음 기록", systemImage: "figure.walk") { presentSheet(.walkCalendarTapped) }
                    .labelStyle(.iconOnly)
                Button("프로필 편집", systemImage: "pencil") { presentSheet(.profileEditTapped) }
                    .labelStyle(.iconOnly)
                    .disabled(store.isSending)
                Button("새 대화", systemImage: "arrow.counterclockwise") { store.send(.resetTapped) }
                    .labelStyle(.iconOnly)
                    .disabled(store.isSending || store.messages.isEmpty)
                #if DEBUG
                Menu("개발 도구", systemImage: "wrench.and.screwdriver") {
                    Button("입력 검사 테스트", systemImage: "checklist") { presentSheet(.guardTestTapped) }
                    Button("소개 다시 보기", systemImage: "sparkles") { presentSheet(.introReplayTapped) }
                    Picker("방 배경", selection: $store.room) {
                        ForEach(RoomTemplate.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    Picker("시간대", selection: $store.timeOverride) {
                        Text("지금 시각").tag(TimeOfDay?.none)
                        ForEach(TimeOfDay.allCases, id: \.self) { Text($0.rawValue).tag(TimeOfDay?.some($0)) }
                    }
                    Picker("밥그릇", selection: $store.bowl) {
                        ForEach(BowlLevel.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    Picker("자세", selection: Binding(
                        get: { store.placement?.pose ?? .stand },
                        set: { store.send(.poseSelected($0)) }
                    )) {
                        ForEach(PetPose.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    Button("자리 옮기기", systemImage: "arrow.left.and.right") { store.send(.petMoveTapped) }
                    Button("생각 풍선 띄우기", systemImage: "bubble") { store.send(.thoughtPreviewTapped) }
                }
                .labelStyle(.iconOnly)
                #endif
            }

            MoodGauge(mood: store.mood)
        }
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .padding(.horizontal, 12)
        .padding(.top, 4)
    }

    private var conversation: some View {
        ScrollViewReader { proxy in
            ScrollView {
                // LazyVStack은 키보드가 열릴 때 움직이는 도중의 말풍선까지 지워서 목록이 잠깐 비어 보여요.
                VStack(spacing: 20) {
                    if store.messages.isEmpty {
                        Text("\(store.persona.safeName)에게 말을 걸어 보세요")
                            .font(.subheadline)
                            .floorCaption()
                            .padding(.top, 24)
                    }
                    ForEach(store.messages) { message in
                        MessageBubble(message: message)
                            .id(message.id)
                    }
                    if store.isSending {
                        TypingBubble()
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding()
                .padding(.top, maxLift)
                .id(Self.listID)
            }
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentInsets.bottom } action: { _, _ in scrollToLast(proxy) }
            .scrollDismissesKeyboard(.immediately)
            .onTapGesture { isInputFocused = false }
            .onChange(of: store.messages.count) { scrollToLast(proxy) }
            .onChange(of: store.isSending) { scrollToLast(proxy) }
        }
    }

    private var curtainEdgeFade: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: curtainGap)
            LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                .frame(height: Self.fadeHeight)
            Color.black
        }
        .ignoresSafeArea(edges: .bottom)
    }

    /// 입력창 뒤와 아래의 말풍선을 지워요. 목록에 마스크를 씌우면 키보드가 움직일 때 어긋나서, 입력창과 같이 움직이는 자리에 둬요.
    private var inputBarEraser: some View {
        Color.clear
            .frame(height: inputBarHeight)
            .background {
                VStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                        .frame(height: Self.fadeHeight)
                    Color.black
                }
                .padding(.top, -Self.fadeHeight)
                .ignoresSafeArea(edges: .bottom)
                .blendMode(.destinationOut)
            }
            .allowsHitTesting(false)
    }

    private var inputBar: some View {
        VStack(spacing: 8) {
            if let errorText = store.errorText {
                Text(errorText)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }

            HStack(alignment: .bottom, spacing: 8) {
                TextField("\(store.persona.safeName)에게 말 걸기", text: $store.input, axis: .vertical)
                    .lineLimit(1...2)
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .frame(minHeight: 40)
                    .background(Brand.surface, in: RoundedRectangle(cornerRadius: 20))
                    .focused($isInputFocused)
                    .submitLabel(.send)
                    .onChange(of: store.input) { old, new in
                        // 여러 줄 입력창은 onSubmit이 불리지 않아서, 엔터로 줄이 바뀌면 되돌리고 보내요.
                        guard new == old + "\n" else { return }
                        store.send(.binding(.set(\.input, old)))
                        store.send(.sendTapped)
                    }
                Button { store.send(.sendTapped) } label: {
                    Image(systemName: "paperplane.fill")
                        .foregroundStyle(Brand.onPrimary)
                        .frame(width: 40, height: 40)
                        .background(Brand.primary, in: Circle())
                        .opacity(store.canSend ? 1 : 0.4)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("보내기")
                .disabled(!store.canSend)
            }
        }
        .padding(10)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func scrollToLast(_ proxy: ScrollViewProxy) {
        withAnimation {
            proxy.scrollTo(Self.listID, anchor: .bottom)
        }
    }

    private var headerDetail: String {
        [store.catalog.breed(code: store.persona.breedCode)?.label, store.persona.stage.label, store.temperament.label]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    private func presentSheet(_ action: ChatFeature.Action) {
        isInputFocused = false
        store.send(action)
    }
}

private struct MessageBubble: View {
    let message: ChatMessage

    private var isUser: Bool { message.role == .user }

    private var lastDialogueID: ReplySegment.ID? {
        message.segments.last { $0.kind == .dialogue }?.id
    }

    var body: some View {
        VStack(alignment: isUser ? .trailing : .leading, spacing: 4) {
            VStack(alignment: isUser ? .trailing : .leading, spacing: 12) {
                ForEach(message.segments) { segment in
                    switch segment.kind {
                    case .dialogue:
                        dialogue(segment.text, hasTail: segment.id == lastDialogueID)
                    case .narration:
                        Text(segment.text)
                            .font(.subheadline)
                            .italic()
                            .floorCaption()
                            .padding(.horizontal, BubbleShape.tailWidth)
                    }
                }
            }
            if let usage = message.usage {
                Text(usage)
                    .font(.caption2)
                    .floorCaption()
            }
        }
        .frame(maxWidth: .infinity, alignment: isUser ? .trailing : .leading)
    }

    private func dialogue(_ text: String, hasTail: Bool) -> some View {
        let tailSide: Edge.Set = isUser ? .trailing : .leading
        let tailWidth = BubbleShape.tailWidth
        return Text(text)
            .foregroundStyle(isUser ? Brand.onPrimary : .primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .padding(tailSide, hasTail ? tailWidth : 0)
            .background(
                BubbleShape(tail: hasTail ? (isUser ? .bottomTrailing : .bottomLeading) : .none)
                    .fill(isUser ? Brand.primary : Brand.surface)
            )
            .padding(tailSide, hasTail ? 0 : tailWidth)
    }
}

extension View {
    /// 마루 배경 위에 바로 놓이는 작은 글이 잘 읽히게 해요.
    fileprivate func floorCaption() -> some View {
        foregroundStyle(.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }
}

#Preview {
    ChatView(store: Store(initialState: ChatFeature.State(persona: .default, catalog: .sample, mood: PetMood(value: 63, absenceDelta: 0))) {
        ChatFeature()
    })
}
