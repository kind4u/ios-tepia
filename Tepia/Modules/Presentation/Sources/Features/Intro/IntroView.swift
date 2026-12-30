import ComposableArchitecture
import DesignSystem
import Domain
import SwiftUI

struct IntroView: View {
    @Bindable var store: StoreOf<IntroFeature>

    private var isLastPage: Bool { store.page.next == nil }

    var body: some View {
        VStack(spacing: 0) {
            Button("건너뛰기") { store.send(.skipTapped) }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .trailing)
                .padding(.horizontal, 20)
                .opacity(isLastPage ? 0 : 1)
                .disabled(isLastPage)
                .accessibilityHidden(isLastPage)

            TabView(selection: $store.page) {
                ForEach(IntroPage.allCases) { page in
                    IntroPageView(page: page)
                        .tag(page)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            HStack(spacing: 8) {
                ForEach(IntroPage.allCases) { page in
                    Capsule()
                        .fill(page == store.page ? Brand.primary : Brand.primary.opacity(0.25))
                        .frame(width: page == store.page ? 20 : 8, height: 8)
                }
            }
            .accessibilityElement()
            .accessibilityLabel("\(IntroPage.allCases.count)쪽 중 \(store.page.rawValue + 1)쪽")

            Button(isLastPage ? "테피 만나러 가기" : "다음") { store.send(.nextTapped) }
                .buttonStyle(.primary)
                .padding(20)
        }
        .animation(.easeInOut(duration: 0.25), value: store.page)
    }
}

private struct IntroPageView: View {
    let page: IntroPage

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var content: some View {
        VStack(spacing: 16) {
            artwork
                .frame(height: 260)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 16)
                .accessibilityHidden(true)
            Text(page.title)
                .font(.title2.bold())
            Text(page.message)
                .foregroundStyle(.secondary)
                .lineSpacing(4)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 28)
        .padding(.top, 72)
    }

    @ViewBuilder private var artwork: some View {
        switch page {
        case .welcome:
            scene(SceneSprite.logo)

        case .walk:
            scene(SceneSprite.walk)

        case .places:
            Grid(horizontalSpacing: 16, verticalSpacing: 12) {
                GridRow { building("home"); building("shelter") }
                GridRow { building("petShop"); building("kennel") }
            }

        case .candidates:
            scene(SceneSprite.greeting)

        case .promise:
            building("shelter")

        case .growth:
            GrowthArtwork()

        case .rebirth:
            HStack(spacing: 4) {
                pet("goldenRetriever", .senior)
                Image(systemName: "arrow.trianglehead.2.clockwise.rotate.90")
                    .font(.title)
                    .foregroundStyle(Brand.accent)
                pet("goldenRetriever", .puppy)
            }
        }
    }

    private func scene(_ image: Image) -> some View {
        image
            .resizable()
            .interpolation(.none)
            .scaledToFit()
    }

    private func pet(_ breedCode: String, _ stage: LifeStage) -> some View {
        PetImage(breedCode: breedCode, stage: stage)
    }

    @ViewBuilder private func building(_ sourceCode: String) -> some View {
        if let image = BuildingSprite.image(sourceCode: sourceCode) {
            Image(uiImage: image)
                .resizable()
                .interpolation(.none)
                .scaledToFit()
        }
    }
}

#Preview {
    IntroView(store: Store(initialState: IntroFeature.State()) {
        IntroFeature()
    })
}
