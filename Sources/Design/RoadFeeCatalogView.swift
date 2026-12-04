import SwiftUI

@MainActor
struct RoadFeeCatalogView: View {
    var body: some View {
        List {
            Section {
                Text(RoadFeeCatalog.disclaimer)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Text("Nova Maps stores no prices and does not infer a route-specific fee from a country-level rule. We verify the official link date; always confirm the current requirement before travel.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            ForEach(RoadFeeCatalog.countryGroups) { group in
                Section(group.countryName) {
                    ForEach(group.requirements) { requirement in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(requirement.kind.title)
                                    .font(.subheadline.weight(.semibold))
                                Spacer(minLength: 0)
                                Text(verbatim: requirement.countryCode)
                                    .font(.caption.weight(.bold).monospaced())
                                    .foregroundStyle(.secondary)
                            }
                            Text(requirement.vehicleCategory)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(requirement.summary)
                                .font(.footnote)
                            if let url = requirement.officialURL {
                                Link("Official information", destination: url)
                                    .font(.footnote.weight(.semibold))
                            }
                            Text(verbatim: "Last verified \(requirement.lastVerified)")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.vertical, 3)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("roadFee.\(requirement.id)")
                    }
                }
            }

            Section {
                Text("Countries without an entry are not presented as toll-free. The architecture accepts verified entries for additional regions without changing the navigation engine.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Tolls and vignettes")
        .accessibilityIdentifier("roadFeeCatalog")
    }
}
