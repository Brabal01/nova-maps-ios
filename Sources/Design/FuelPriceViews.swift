import SwiftUI

extension FuelPrice.Kind {
    /// A localized name for the fuel kind. The original source name stays visible next to it.
    var localizedName: LocalizedStringKey {
        switch self {
        case .e10: "Gasoline E10"
        case .sp95: "Gasoline SP95"
        case .sp98: "Gasoline SP98"
        case .gazole: "Diesel"
        case .e85: "Ethanol E85"
        case .gplc: "LPG"
        }
    }
}

/// The confirmed fuel prices of one station.
///
/// Every price carries its own publication time and the source attribution. A price that is
/// older than the freshness window is presented as an older price and never as the current one.
/// Unknown kinds are simply absent; they are never filled with an average or a guess.
@MainActor
struct FuelPriceSection: View {
    let store: FuelPriceStore

    @Environment(\.locale) private var locale

    var body: some View {
        if let station = store.station {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Label("Fuel prices", systemImage: "fuelpump.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(NovaPalette.textPrimary)
                    Spacer(minLength: 8)
                    if store.availability == .stale {
                        Text("Older price")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(NovaPalette.warning)
                    }
                }

                if store.availableKinds.isEmpty {
                    Text("Price is not available")
                        .font(.footnote)
                        .foregroundStyle(NovaPalette.textSecondary)
                } else {
                    ForEach(store.availableKinds, id: \.self) { kind in
                        if let price = station.price(for: kind) {
                            fuelRow(kind: kind, price: price)
                        }
                    }
                }

                if let reported = store.newestReportedAt {
                    Text("Reported \(reported.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption2)
                        .foregroundStyle(NovaPalette.textSecondary)
                }

                Link(destination: station.attribution.datasetURL) {
                    Label(station.attribution.providerName, systemImage: "arrow.up.right.square")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(NovaPalette.accent)
                }
                Text(station.attribution.license)
                    .font(.caption2)
                    .foregroundStyle(NovaPalette.textSecondary)
            }
            .padding(12)
            .novaGlassCard(radius: 16)
            .accessibilityIdentifier("fuelPriceSection")
        }
    }

    private func fuelRow(kind: FuelPrice.Kind, price: FuelPrice) -> some View {
        HStack(spacing: 10) {
            Text(kind.localizedName)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(NovaPalette.textPrimary)
            if kind.sourceName != kind.rawValue.uppercased() {
                Text(verbatim: kind.sourceName)
                    .font(.caption2)
                    .foregroundStyle(NovaPalette.textSecondary)
            }
            Spacer(minLength: 8)
            Text(verbatim: formatted(price))
                .font(.subheadline.weight(.bold).monospacedDigit())
                .foregroundStyle(NovaPalette.textPrimary)
        }
        .frame(minHeight: 28)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("fuelPriceRow")
    }

    private func formatted(_ price: FuelPrice) -> String {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 3
        formatter.maximumFractionDigits = 3
        let amount = formatter.string(from: price.price as NSDecimalNumber) ?? "\(price.price)"
        let unit = price.unit == .litre ? "/l" : "/gal"
        return "\(amount) \(price.currency)\(unit)"
    }
}
