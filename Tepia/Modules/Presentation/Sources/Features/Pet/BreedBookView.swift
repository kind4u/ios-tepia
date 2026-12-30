import ComposableArchitecture
import DesignSystem
import Domain
import SwiftUI

struct BreedBookView: View {
    let store: StoreOf<PetFeature>

    private static let spacing: CGFloat = 12
    private static let columns = Array(repeating: GridItem(.flexible(), spacing: spacing), count: 2)

    var body: some View {
        Group {
            if let metBreeds = store.metBreeds {
                ScrollView {
                    VStack(alignment: .leading, spacing: Self.spacing) {
                        Text("\(store.catalog.breeds.count)종 중 \(store.metCount ?? 0)종을 만났어요")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        LazyVGrid(columns: Self.columns, spacing: Self.spacing) {
                            ForEach(store.breeds) { breed in
                                BreedCard(breed: breed, firstMetAt: metBreeds[breed.code])
                            }
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                }
            } else if store.isBreedBookUnavailable {
                ContentUnavailableView {
                    Label("도감을 불러오지 못했어요", systemImage: "wifi.exclamationmark")
                } description: {
                    Text("인터넷 연결을 확인하고 다시 시도해 주세요.")
                } actions: {
                    Button("다시 시도") { store.send(.task) }
                }
            } else {
                ProgressView()
            }
        }
        .navigationTitle("테피 도감")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct BreedCard: View {
    let breed: Breed
    let firstMetAt: Date?

    private var isMet: Bool { firstMetAt != nil }

    var body: some View {
        VStack(spacing: 8) {
            PetImage(breedCode: breed.code, stage: .adult, isSilhouette: !isMet)
                .foregroundStyle(.primary.opacity(0.45))
                .frame(height: 96)
                .frame(maxWidth: .infinity)
            VStack(spacing: 2) {
                Text(isMet ? breed.label : "???")
                    .font(.subheadline.bold())
                    .foregroundStyle(isMet ? .primary : .secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(firstMetAt?.metDateText ?? "아직 못 만났어요")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .overlay(alignment: .topTrailing) {
            if breed.isRare {
                RareBadge()
                    .padding(10)
            }
        }
        .petCard(isRare: breed.isRare)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel((isMet ? breed.label : "아직 못 만난 견종") + (breed.isRare ? ", 희귀" : ""))
        .accessibilityValue(firstMetAt.map { "\($0.metDateText)에 처음 만남" } ?? "")
    }
}

#Preview {
    NavigationStack {
        BreedBookView(store: Store(initialState: {
            var state = PetFeature.State(persona: .default, catalog: .sample)
            state.metBreeds = ["maltese": .now]
            return state
        }()) { PetFeature() })
    }
}
