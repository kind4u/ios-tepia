import ComposableArchitecture
import DesignSystem
import Domain
import SwiftUI

/// 위쪽 방에서 고른 모습을 바로 볼 수 있게 화면 아래쪽만 덮어요.
struct RoomDecorationView: View {
    @Bindable var store: StoreOf<RoomDecorationFeature>

    private static let spacing: CGFloat = 10
    private static let margin: CGFloat = 16
    private static let cardsPerPage: CGFloat = 3.5

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                Picker("종류", selection: $store.slot) {
                    ForEach(DecorationSlot.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, Self.margin)

                items

                if let saveError = store.saveError {
                    Text(saveError)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
                Spacer(minLength: 0)
            }
            .padding(.top, 8)
            .navigationTitle("방 꾸미기")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { store.send(.cancelTapped) }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if store.isSaving {
                        ProgressView()
                    } else {
                        Button("완료") { store.send(.doneTapped) }
                    }
                }
            }
        }
        .presentationDetents([.fraction(0.4)])
        .presentationBackgroundInteraction(.enabled)
        .presentationBackground(Color(.systemBackground))
        .interactiveDismissDisabled(store.isSaving)
    }

    private var items: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: Self.spacing) {
                    card(label: "비우기", isSelected: store.draft[store.slot] == nil) {
                        Image(systemName: "nosign")
                            .font(.title)
                            .foregroundStyle(.secondary)
                    } action: {
                        store.send(.clearTapped)
                    }
                    ForEach(store.slot.items) { item in
                        let isOwned = store.saved.ownedItems.contains(item)
                        card(
                            label: isOwned ? item.label : lockedLabel(item),
                            isSelected: store.draft[store.slot] == item,
                            isExclusive: item.requiredBreedCode != nil
                        ) {
                            thumbnail(item, isOwned: isOwned)
                        } action: {
                            store.send(.itemTapped(item))
                        }
                        .id(item)
                        .disabled(!isOwned)
                        .accessibilityLabel(isOwned ? item.label : "\(item.label), 잠김, \(lockedLabel(item))")
                    }
                }
                .padding(.horizontal, Self.margin)
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)
            .onAppear { proxy.scrollTo(store.draft[store.slot], anchor: .center) }
            .id(store.slot)
        }
    }

    private func card(
        label: String,
        isSelected: Bool,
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
                    .frame(height: 72)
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
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .containerRelativeFrame(.horizontal) { width, _ in
            (width - Self.margin - Self.spacing * Self.cardsPerPage.rounded(.down)) / Self.cardsPerPage
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private func thumbnail(_ item: DecorationItem, isOwned: Bool) -> some View {
        if let image = FurnitureSprite.image(named: item.rawValue) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .opacity(isOwned ? 1 : 0.35)
                .overlay {
                    if !isOwned {
                        Image(systemName: "lock.fill")
                            .font(.title3)
                            .foregroundStyle(Brand.rare)
                    }
                }
        }
    }

    private func lockedLabel(_ item: DecorationItem) -> String {
        guard let code = item.requiredBreedCode else { return item.label }
        return "\(store.catalog.breed(code: code)?.label ?? "희귀 견종") 입양"
    }
}
