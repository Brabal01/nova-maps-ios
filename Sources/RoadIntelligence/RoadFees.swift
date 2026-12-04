import Foundation

/// A verified country-level road-fee requirement. This catalog deliberately stores no prices:
/// official sources remain the authority for current amounts, vehicle categories and exemptions.
struct RoadFeeRequirement: Identifiable, Equatable, Sendable {
    enum Kind: String, Codable, Equatable, Sendable {
        case motorwayVignette
        case distanceToll
        case heavyVehicleToll
        case sectionToll

        var title: String {
            switch self {
            case .motorwayVignette: String(localized: "Motorway vignette")
            case .distanceToll: String(localized: "Distance-based toll")
            case .heavyVehicleToll: String(localized: "Heavy-vehicle toll")
            case .sectionToll: String(localized: "Section toll")
            }
        }
    }

    let id: String
    let countryCode: String
    let countryName: String
    let kind: Kind
    let vehicleCategory: String
    let summary: String
    let officialLink: String
    /// ISO-8601 date of the last manual verification against the official source.
    let lastVerified: String

    var officialURL: URL? { URL(string: officialLink) }
}

/// A globally extensible, conservative fee catalog for the initial Central-European travel region.
/// A missing country is explicitly unknown, never toll-free. A country-level entry never proves
/// that a specific route requires a fee.
enum RoadFeeCatalog {
    static let lastVerified = "2026-12-04"

    static let entries: [RoadFeeRequirement] = [
        RoadFeeRequirement(
            id: "cz-motorway-vignette",
            countryCode: "CZ",
            countryName: String(localized: "Czechia"),
            kind: .motorwayVignette,
            vehicleCategory: String(localized: "Four-wheeled motor vehicles up to 3.5 t"),
            summary: String(localized: "Electronic motorway vignette for tolled motorway sections. Motorcycles and trailers are outside the general vignette requirement; verify exemptions and validity at the official state e-shop."),
            officialLink: "https://edalnice.gov.cz/en",
            lastVerified: "2026-12-04"
        ),
        RoadFeeRequirement(
            id: "sk-motorway-vignette",
            countryCode: "SK",
            countryName: String(localized: "Slovakia"),
            kind: .motorwayVignette,
            vehicleCategory: String(localized: "Motor vehicles up to 3.5 t"),
            summary: String(localized: "Electronic motorway vignette for designated motorway sections. Verify the current vehicle category and exempt vehicles at the official national e-shop."),
            officialLink: "https://www.eznamka.sk/",
            lastVerified: "2026-12-04"
        ),
        RoadFeeRequirement(
            id: "at-motorway-vignette",
            countryCode: "AT",
            countryName: String(localized: "Austria"),
            kind: .motorwayVignette,
            vehicleCategory: String(localized: "Cars, motorcycles and campers up to 3.5 t TPMLM"),
            summary: String(localized: "Vignette required on motorways and expressways for vehicles up to 3.5 t. Some sections also have separate section tolls."),
            officialLink: "https://www.asfinag.at/en/toll/vignette/",
            lastVerified: "2026-12-04"
        ),
        RoadFeeRequirement(
            id: "at-heavy-vehicle-toll",
            countryCode: "AT",
            countryName: String(localized: "Austria"),
            kind: .heavyVehicleToll,
            vehicleCategory: String(localized: "Vehicles over 3.5 t TPMLM"),
            summary: String(localized: "Distance-based GO-Box toll for heavy vehicles on the motorway and expressway network."),
            officialLink: "https://www.asfinag.at/en/toll/",
            lastVerified: "2026-12-04"
        ),
        RoadFeeRequirement(
            id: "de-heavy-vehicle-toll",
            countryCode: "DE",
            countryName: String(localized: "Germany"),
            kind: .heavyVehicleToll,
            vehicleCategory: String(localized: "Goods vehicles and combinations over 3.5 t TPMLM"),
            summary: String(localized: "No general passenger-car motorway vignette. A distance-based HGV toll applies to goods vehicles over 3.5 t on federal motorways and federal trunk roads; verify exemptions and vehicle class."),
            officialLink: "https://www.balm.bund.de/EN/Topics/HGVTolls/hgvtolls.html",
            lastVerified: "2026-12-04"
        ),
        RoadFeeRequirement(
            id: "pl-distance-toll",
            countryCode: "PL",
            countryName: String(localized: "Poland"),
            kind: .distanceToll,
            vehicleCategory: String(localized: "Selected motorway sections; heavy vehicles and buses via e-TOLL"),
            summary: String(localized: "Some motorway sections charge light vehicles, while e-TOLL applies to vehicles over 3.5 t and buses. Verify the specific section, operator and vehicle class."),
            officialLink: "https://etoll.gov.pl/en/",
            lastVerified: "2026-12-04"
        ),
        RoadFeeRequirement(
            id: "hu-motorway-vignette",
            countryCode: "HU",
            countryName: String(localized: "Hungary"),
            kind: .motorwayVignette,
            vehicleCategory: String(localized: "Motorcycles, passenger cars and vehicles up to 3.5 t"),
            summary: String(localized: "E-vignette required for designated toll expressways. Heavy vehicles use the separate e-toll system; verify the current category and validity."),
            officialLink: "https://nemzetiutdij.hu/en/",
            lastVerified: "2026-12-04"
        )
    ]

    struct CountryGroup: Identifiable, Equatable, Sendable {
        let countryCode: String
        let countryName: String
        let requirements: [RoadFeeRequirement]
        var id: String { countryCode }
    }

    static var countryGroups: [CountryGroup] {
        var ordered: [String] = []
        for entry in entries where !ordered.contains(entry.countryCode) {
            ordered.append(entry.countryCode)
        }
        return ordered.compactMap { code in
            let items = entries.filter { $0.countryCode == code }
            guard let first = items.first else { return nil }
            return CountryGroup(countryCode: code, countryName: first.countryName, requirements: items)
        }
    }

    static func requirements(for countryCode: String) -> [RoadFeeRequirement] {
        entries.filter { $0.countryCode == countryCode.uppercased() }
    }

    static func hasVerifiedRequirement(for countryCode: String) -> Bool {
        !requirements(for: countryCode).isEmpty
    }

    static let disclaimer = String(localized: "Country-level information only. A vignette country does not mean every route requires a fee. Official sources are authoritative for prices, vehicle categories and exemptions.")
}
