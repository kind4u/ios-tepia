import DesignSystem
import Domain
import SwiftUI

struct CandidateCard: View {
    let candidate: AdoptionCandidate
    let catalog: PersonaCatalog
    let isSelected: Bool
    let action: () -> Void

    private var breed: Breed? { catalog.breed(code: candidate.breedCode) }
    private var isRare: Bool { breed?.isRare == true }
    private var temperament: Temperament { catalog.temperament(for: candidate) }

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                PetImage(breedCode: candidate.breedCode, stage: candidate.stage)
                    .frame(width: 88, height: 88)
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Text(breed?.label ?? candidate.breedCode)
                            .font(.headline)
                        if isRare {
                            RareBadge()
                        }
                        Spacer(minLength: 0)
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(checkStyle)
                    }
                    Text("\(candidate.ageDescription) · \(temperament.label)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    TemperamentStatsView(temperament: temperament, showsAttitude: false)
                }
            }
            .padding()
            .contentShape(Rectangle())
            .background {
                if isRare {
                    PearlBackground()
                } else {
                    Brand.surface
                }
            }
            .clipShape(shape)
            .overlay { shape.strokeBorder(borderStyle, lineWidth: isSelected ? 2.5 : (isRare ? 1.5 : 1)) }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 12) }

    private var checkStyle: AnyShapeStyle {
        guard isSelected else { return AnyShapeStyle(.secondary) }
        return isRare ? AnyShapeStyle(Brand.rare) : AnyShapeStyle(Brand.primary)
    }

    private var borderStyle: AnyShapeStyle {
        if isRare { return AnyShapeStyle(Brand.rare) }
        return AnyShapeStyle(Brand.primary.opacity(isSelected ? 1 : 0.35))
    }
}

struct RareBadge: View {
    var body: some View {
        Text("희귀")
            .font(.caption2.bold())
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .foregroundStyle(Brand.onRare)
            .background(Capsule().fill(Brand.rare))
    }
}

#Preview {
    VStack {
        CandidateCard(
            candidate: AdoptionCandidate(slot: 1, sourceCode: "petShop", breedCode: "shiba", temperamentCode: "aloof", ageMonths: 3),
            catalog: .sample,
            isSelected: true
        ) {}
        CandidateCard(
            candidate: AdoptionCandidate(slot: 2, sourceCode: "petShop", breedCode: "maltese", temperamentCode: "lively", ageMonths: 18),
            catalog: .sample,
            isSelected: false
        ) {}
    }
    .padding()
}
