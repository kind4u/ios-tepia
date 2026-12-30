import ComposableArchitecture
import DesignSystem
import Domain
import SwiftUI

struct RoomDecorationView: View {
    @Bindable var store: StoreOf<RoomDecorationFeature>

    private static let spacing: CGFloat = 10
    private static let columns = Array(repeating: GridItem(.flexible(), spacing: spacing), count: 3)
    private static let thumbnailHeight: CGFloat = 72

    var body: some View {
        NavigationStack {
            Group {
                if store.saved != nil {
                    editor
                } else if store.isUnavailable {
                    ContentUnavailableView {
                        Label("방을 불러오지 못했어요", systemImage: "wifi.exclamationmark")
                    } description: {
                        Text("인터넷 연결을 확인하고 다시 시도해 주세요.")
                    } actions: {
                        Button("다시 시도") { store.send(.task) }
                    }
                } else {
                    ProgressView()
                }
            }
            .navigationTitle("꾸미기")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if store.hasChanges {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("되돌리기", systemImage: "arrow.counterclockwise") { store.send(.revertTapped) }
                            .disabled(store.isSaving)
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        if store.isSaving {
                            ProgressView()
                        } else {
                            Button("적용", systemImage: "checkmark", role: .confirm) { store.send(.applyTapped) }
                                .tint(.blue)
                        }
                    }
                }
            }
        }
        .task { store.send(.task) }
    }

    private var editor: some View {
        VStack(spacing: 12) {
            RoomPreview(decoration: store.preview)
                .padding(.horizontal)

            if let saveError = store.saveError {
                Text(saveError)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }

            Picker("종류", selection: $store.slot) {
                ForEach(DecorationSlot.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)

            ScrollView {
                LazyVGrid(columns: Self.columns, spacing: Self.spacing) {
                    items
                }
                .padding(.horizontal)
                .padding(.vertical, 2)
            }
            .id(store.slot)
        }
        .padding(.top, 4)
    }

    @ViewBuilder
    private var items: some View {
        let slot = store.slot
        if slot.canBeEmpty {
            card(label: "비우기", isSelected: store.preview[slot] == nil, isApplied: store.applied?[slot] == nil) {
                Image(systemName: "nosign")
                    .font(.title)
                    .foregroundStyle(.secondary)
            } action: {
                store.send(.clearTapped)
            }
        }
        ForEach(slot.items) { item in
            let isOwned = store.saved?.ownedItems.contains(item) == true
            card(
                label: isOwned ? item.label : lockedLabel(item),
                isSelected: store.preview[slot] == item,
                isApplied: store.applied?[slot] == item,
                isExclusive: item.requiredBreedCode != nil
            ) {
                thumbnail(item)
                    .opacity(isOwned ? 1 : 0.35)
                    .overlay {
                        if !isOwned {
                            Image(systemName: "lock.fill")
                                .font(.title3)
                                .foregroundStyle(Brand.rare)
                        }
                    }
            } action: {
                store.send(.itemTapped(item))
            }
            .disabled(!isOwned)
            .accessibilityLabel(isOwned ? item.label : "\(item.label), 잠김, \(lockedLabel(item))")
        }
    }

    private func card(
        label: String,
        isSelected: Bool,
        isApplied: Bool,
        isExclusive: Bool = false,
        @ViewBuilder content: () -> some View,
        action: @escaping () -> Void
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12)
        let border = isExclusive ? AnyShapeStyle(Brand.rare) : AnyShapeStyle(Brand.primary.opacity(isSelected ? 1 : 0.35))
        return Button(action: action) {
            VStack(spacing: 6) {
                content()
                    .frame(maxWidth: .infinity)
                    .frame(height: Self.thumbnailHeight)
                Text(label)
                    .font(.caption)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(8)
            .background {
                if isExclusive {
                    PearlBackground()
                } else {
                    Brand.surface
                }
            }
            .clipShape(shape)
            .overlay { shape.strokeBorder(border, lineWidth: isSelected ? 2.5 : 1) }
            .overlay(alignment: .topTrailing) {
                if isApplied {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Brand.onPrimary, Brand.primary)
                        .padding(6)
                }
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityValue(isApplied ? "적용 중" : "")
    }

    @ViewBuilder
    private func thumbnail(_ item: DecorationItem) -> some View {
        if let room = RoomTemplate(rawValue: item.rawValue) {
            Color.clear
                .overlay(alignment: .top) {
                    ZStack {
                        room.image.resizable()
                        room.windowOverlay(at: .day)?.resizable()
                    }
                    .aspectRatio(RoomTemplate.canvas, contentMode: .fill)
                }
                .clipShape(RoundedRectangle(cornerRadius: 6))
        } else if let image = FurnitureSprite.image(named: item.rawValue) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
        }
    }

    private func lockedLabel(_ item: DecorationItem) -> String {
        guard let code = item.requiredBreedCode else { return item.label }
        return "\(store.catalog.breed(code: code)?.label ?? "희귀 견종") 입양"
    }
}

/// 테피 없이 가구가 놓이는 곳만 잘라서 보여 줘요. 색을 고르기 쉽게 늘 낮이에요.
private struct RoomPreview: View {
    let decoration: RoomDecoration

    /// 배경 그림에서 보여 줄 아래쪽 끝이에요. 러그 바로 아래예요.
    private static let bottom: CGFloat = 800
    private static let aspectRatio: CGFloat = 1.4

    var body: some View {
        Color.clear
            .aspectRatio(Self.aspectRatio, contentMode: .fit)
            .overlay {
                GeometryReader { proxy in
                    let canvas = RoomTemplate.canvas
                    let scale = proxy.size.width / canvas.width
                    PetRoom(breedCode: nil, stage: .adult, decoration: decoration)
                        .frame(width: proxy.size.width, height: canvas.height * scale)
                        .offset(y: proxy.size.height - Self.bottom * scale)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .accessibilityHidden(true)
    }
}

#Preview {
    RoomDecorationView(store: Store(initialState: RoomDecorationFeature.State(catalog: .sample)) {
        RoomDecorationFeature()
    })
}
