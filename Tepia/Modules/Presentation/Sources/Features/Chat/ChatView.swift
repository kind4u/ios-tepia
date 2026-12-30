import ComposableArchitecture
import DesignSystem
import Domain
import SwiftUI

struct ChatView: View {
    @Bindable var store: StoreOf<ChatFeature>
    var decoration: RoomDecoration?
    @FocusState private var isInputFocused: Bool
    @State private var sceneHeight: CGFloat = 0
    @State private var topInset: CGFloat = 0
    @State private var headerHeight: CGFloat = 0
    @State private var inputBarHeight: CGFloat = 0
    @State private var messagesHeight: CGFloat = 0
    @State private var visibleListHeight: CGFloat = 0

    private static let listID = "messages"
    private static let fadeHeight: CGFloat = 20
    private static let openCurtainGap: CGFloat = 8

    private var maxLift: CGFloat { sceneHeight * 0.11 }

    private var sceneLift: CGFloat { isInputFocused ? maxLift : 0 }

    /// 목록 높이가 키보드와 따로 바뀌면 말풍선이 출렁여서, 목록은 늘 상단 UI 바로 아래에서 시작하고 커튼만 움직여요.
    private var closedCurtainGap: CGFloat {
        max(Self.openCurtainGap, sceneHeight * PetRoom.stageBottom - topInset - headerHeight)
    }

    private var curtainGap: CGFloat { isInputFocused ? Self.openCurtainGap : closedCurtainGap }

    private var listTopPadding: CGFloat {
        guard isInputFocused else { return closedCurtainGap }
        return min(closedCurtainGap, max(Self.openCurtainGap, visibleListHeight - messagesHeight))
    }

    var body: some View {
        VStack(spacing: 0) {
            header
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
            conversation
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    Color.clear
                        .frame(height: inputBarHeight)
                        .allowsHitTesting(false)
                }
                .mask { inputBarCutout }
                .mask { curtainEdgeFade }
                .background {
                    Color.black.opacity(0.4)
                        .padding(.top, curtainGap)
                        .ignoresSafeArea(edges: [.horizontal, .bottom])
                }
                .overlay(alignment: .top) {
                    Color.clear
                        .frame(height: curtainGap)
                        .contentShape(Rectangle())
                        .onTapGesture { isInputFocused = false }
                        .accessibilityHidden(true)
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
                    time: store.timeOverride ?? TimeOfDay(date: context.date),
                    bowl: store.bowl,
                    placement: store.placement,
                    thought: store.thought,
                    decoration: decoration
                )
            }
                .offset(y: -sceneLift)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { sceneHeight = $0 }
                .ignoresSafeArea()
                .onTapGesture { isInputFocused = false }
        }
        .animation(.easeOut(duration: 0.25), value: isInputFocused)
        .sheet(item: $store.scope(state: \.destination?.profileEditor, action: \.destination.profileEditor)) { store in
            ProfileEditorView(store: store)
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            MoodGauge(mood: store.mood, title: store.persona.safeName)
                .background(.regularMaterial, in: .capsule)
            headerButton("프로필 편집", systemImage: "pencil") { presentSheet(.profileEditTapped) }
                .disabled(store.isSending)
            headerButton("새 대화", systemImage: "arrow.counterclockwise") { store.send(.resetTapped) }
                .disabled(store.isSending || !store.hasConversation)
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
    }

    private func headerButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .labelStyle(.iconOnly)
                .font(.subheadline)
                .frame(width: 36, height: 36)
                .contentShape(.circle)
        }
        .background(.regularMaterial, in: .circle)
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
                        MessageBubble(message: message, segments: store.state.visibleSegments(of: message))
                            .id(message.id)
                    }
                    if store.isTyping || store.revealedCount != nil {
                        // 새 조각이 떠오른 뒤에 그 아래에서 다시 나타나야 점이 튀어 내려가 보이지 않아요.
                        TypingBubble()
                            .fadeUp(order: store.isTyping ? 0 : 4)
                            .id(store.revealedCount)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding()
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { messagesHeight = $0 }
                .padding(.top, listTopPadding)
                .id(Self.listID)
            }
            .defaultScrollAnchor(.bottom, for: .sizeChanges)
            .onScrollGeometryChange(for: CGFloat.self) { $0.containerSize.height } action: { visibleListHeight = $1 }
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentSize.height - $0.containerSize.height } action: { _, _ in scrollToLast(proxy) }
            .scrollDismissesKeyboard(.never)
            .contentShape(Rectangle())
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

    /// 커튼 마스크와 합치면 키보드와 커튼의 움직임이 섞여 입력창과 어긋날 수 있어서 따로 둬요.
    /// destinationOut으로 지우면 PIP와 겹칠 때 검은 판이 그대로 보여서 마스크를 써요.
    private var inputBarCutout: some View {
        VStack(spacing: 0) {
            Color.black
            LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: Self.fadeHeight)
            Color.clear.frame(height: inputBarHeight)
        }
    }

    private var inputBar: some View {
        VStack(spacing: 6) {
            if let errorText = store.errorText {
                Text(errorText)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
            }

            HStack(alignment: .bottom, spacing: 4) {
                TextField("\(store.persona.safeName)에게 말 걸기", text: $store.input, axis: .vertical)
                    .lineLimit(1...2)
                    .textFieldStyle(.plain)
                    .padding(.leading, 14)
                    .padding(.vertical, 8)
                    .frame(minHeight: 38)
                    .focused($isInputFocused)
                Button { store.send(.sendTapped) } label: {
                    Image(systemName: "paperplane.fill")
                        .font(.footnote)
                        .foregroundStyle(Brand.onPrimary)
                        .frame(width: 30, height: 30)
                        .background(Brand.primary, in: Circle())
                        .opacity(store.canSend ? 1 : 0.4)
                        .padding(4)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("보내기")
                .disabled(!store.canSend)
            }
            .background(Brand.surface, in: RoundedRectangle(cornerRadius: 19))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }

    private func scrollToLast(_ proxy: ScrollViewProxy) {
        withAnimation {
            proxy.scrollTo(Self.listID, anchor: .bottom)
        }
    }

    private func presentSheet(_ action: ChatFeature.Action) {
        isInputFocused = false
        store.send(action)
    }
}

private struct MessageBubble: View {
    let message: ChatMessage
    let segments: [ReplySegment]

    private var isUser: Bool { message.role == .user }

    private var lastDialogueID: ReplySegment.ID? {
        segments.last { $0.kind == .dialogue }?.id
    }

    var body: some View {
        VStack(alignment: isUser ? .trailing : .leading, spacing: 4) {
            VStack(alignment: isUser ? .trailing : .leading, spacing: 12) {
                ForEach(segments) { segment in
                    Group {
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
                    .fadeUp()
                }
            }
            if let usage = message.usage, segments.count == message.segments.count {
                Text(usage)
                    .font(.caption2)
                    .floorCaption()
                    .fadeUp()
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
