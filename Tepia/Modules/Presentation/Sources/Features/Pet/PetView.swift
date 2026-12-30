import ComposableArchitecture
import DesignSystem
import Domain
import SwiftUI

struct PetView: View {
    @Bindable var store: StoreOf<PetFeature>
    let mood: PetMood?

    private static let spacing: CGFloat = 12

    private var persona: PetPersona { store.persona }
    private var breed: Breed? { store.catalog.breed(code: persona.breedCode) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Self.spacing) {
                    profileCard
                        .fadeUp()
                    row(order: 1) { moodCard } _: { temperamentCard }
                    row(order: 2) { metCard } _: { addressCard }
                    row(order: 3) {
                        choiceCard("좋아하는 것", systemImage: "heart.fill", choices: persona.favorites.ordered.map(\.label))
                    } _: {
                        choiceCard("무서워하는 것", systemImage: "cloud.bolt.fill", choices: persona.fears.ordered.map(\.label))
                    }
                    breedBookCard
                        .fadeUp(order: 4)
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
            }
            .navigationTitle("테피")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(item: $store.scope(state: \.editor, action: \.editor)) { store in
                ProfileEditorView(store: store)
            }
            .navigationDestination(isPresented: $store.isBreedBookPresented) {
                BreedBookView(store: store)
            }
        }
        .task { store.send(.task) }
    }

    private var profileCard: some View {
        Button { store.send(.editTapped) } label: {
            VStack(spacing: 12) {
                PetImage(breedCode: persona.breedCode ?? "", stage: persona.stage)
                    .frame(width: 144, height: 144)
                VStack(spacing: 6) {
                    HStack(spacing: 6) {
                        Text(persona.safeName)
                            .font(.title2.bold())
                        if breed?.isRare == true {
                            RareBadge()
                        }
                    }
                    Text([breed?.label, persona.ageDescription, persona.stage.label].compactMap(\.self).joined(separator: " · "))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(20)
            .overlay(alignment: .topTrailing) {
                Label("정보 수정", systemImage: "pencil")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(14)
            }
            .petCard(isRare: breed?.isRare == true)
        }
        .buttonStyle(.plain)
        .accessibilityHint("정보 수정 화면을 열어요")
    }

    private var moodCard: some View {
        let value = mood?.value ?? 0
        return card("기분", systemImage: "face.smiling") {
            Text(mood.map { "\($0.value)" } ?? "–")
                .font(.title.bold().monospacedDigit())
                .contentTransition(.numericText(value: Double(value)))
            Spacer(minLength: 0)
            GeometryReader { proxy in
                Capsule()
                    .fill(PetMood.tint(for: value).gradient)
                    .frame(width: max(proxy.size.height, proxy.size.width * Double(value) / 100))
                    .opacity(mood == nil ? 0 : 1)
            }
            .frame(height: 10)
            .background(.fill.tertiary, in: .capsule)
            .accessibilityHidden(true)
        }
    }

    private var temperamentCard: some View {
        let temperament = store.catalog.temperament(for: persona)
        return card("성격", systemImage: "sparkles") {
            Text(temperament.label)
                .font(.headline)
            TemperamentStatsView(temperament: temperament, showsAttitude: false)
        }
    }

    private var metCard: some View {
        card("만난 날", systemImage: "calendar") {
            if let metAt = persona.metAt {
                TimelineView(.everyMinute) { context in
                    Text("함께한 지 \(persona.daysTogether(now: context.date) ?? 1)일째")
                        .font(.headline)
                }
                Text(metAt.metDateText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            if let source = store.catalog.adoptionSource(code: persona.adoptionSourceCode) {
                Text(source.label)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var addressCard: some View {
        card("나를 부르는 호칭", systemImage: "quote.bubble") {
            Text(persona.address?.label ?? "부르지 않음")
                .font(.headline)
                .foregroundStyle(persona.address == nil ? .secondary : .primary)
        }
    }

    private func choiceCard(_ title: String, systemImage: String, choices: [String]) -> some View {
        card(title, systemImage: systemImage) {
            Text(choices.isEmpty ? "아직 없어요" : choices.joined(separator: ", "))
                .font(.subheadline)
                .foregroundStyle(choices.isEmpty ? .secondary : .primary)
        }
    }

    private var breedBookCard: some View {
        Button { store.send(.breedBookTapped) } label: {
            HStack(spacing: 12) {
                Image(systemName: "book.closed.fill")
                    .font(.title2)
                    .foregroundStyle(Brand.accent)
                VStack(alignment: .leading, spacing: 4) {
                    Text("테피 도감")
                        .font(.headline)
                    Text(store.metCount.map { "\(store.catalog.breeds.count)종 중 \($0)종을 만났어요" } ?? "지금까지 만난 테피를 모아 봐요")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.bold())
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .padding(16)
            .petCard()
        }
        .buttonStyle(.plain)
    }

    /// 나란한 두 카드의 높이를 더 긴 쪽에 맞춰요.
    private func row(order: Int, @ViewBuilder _ leading: () -> some View, @ViewBuilder _ trailing: () -> some View) -> some View {
        HStack(spacing: Self.spacing) {
            leading()
            trailing()
        }
        .fixedSize(horizontal: false, vertical: true)
        .fadeUp(order: order)
    }

    private func card(_ title: String, systemImage: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: systemImage)
                .font(.footnote)
                .foregroundStyle(.secondary)
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .petCard()
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    PetView(
        store: Store(initialState: PetFeature.State(persona: .default, catalog: .sample)) { PetFeature() },
        mood: PetMood(value: 63, absenceDelta: 0)
    )
}
