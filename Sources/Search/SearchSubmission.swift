import Foundation
import MapKit

/// Where a search request originated. Used only for anonymized diagnostics; never persisted with
/// the query text or coordinates.
enum SearchEntryPoint: String, Codable, Equatable, Sendable {
    case textField
    case upperCategoryStrip
    case mainSearchPanel
    case findNearby
    case typedCategory
    case typedSearch
    case categorySuggestion
    case searchHistory
    case searchThisArea
    case searchWiderArea
    case searchRetry
    case providerChange
    case programmatic

    var displayName: String {
        switch self {
        case .textField: "text field"
        case .upperCategoryStrip: "upper category strip"
        case .mainSearchPanel: "main search panel"
        case .findNearby: "find nearby"
        case .typedCategory: "typed category"
        case .typedSearch: "typed search"
        case .categorySuggestion: "category suggestion"
        case .searchHistory: "search history"
        case .searchThisArea: "search this area"
        case .searchWiderArea: "search wider area"
        case .searchRetry: "search retry"
        case .providerChange: "provider change"
        case .programmatic: "programmatic"
        }
    }
}

/// The committed action behind a search request. The action is deliberately separate from the
/// display text so a programmatically assigned category title can never be mistaken for typing.
enum SearchActionKind: String, Codable, Equatable, Sendable {
    case textEdit
    case category
    case text
    case suggestion
    case areaSearch
    case widerArea
    case retry
    case providerChange
    case clear
}

/// Geographic eligibility for local search results.
///
/// A category tap is a local request. Provider results outside the visible neighbourhood must not
/// leak into the committed list, markers, counts or camera targets merely because the provider
/// returned them. The radius is derived from the current visible map area, with a floor for very
/// tight viewports and a ceiling that prevents a country-scale viewport from becoming a global
/// category query. Explicit locality and free-text searches are never filtered by this policy.
enum SearchLocalRelevancePolicy {
    static let minimumRadiusMeters: Double = 10_000
    static let maximumRadiusMeters: Double = 35_000
    static let radiusMultiplier: Double = 1.25

    /// Half of the smaller visible dimension in meters.
    static func visibleRadiusMeters(_ region: MKCoordinateRegion) -> Double {
        let latitudeMeters = region.span.latitudeDelta * 111_000
        let longitudeScale = max(0.15, cos(region.center.latitude * .pi / 180))
        let longitudeMeters = region.span.longitudeDelta * 111_000 * longitudeScale
        return max(0, min(latitudeMeters, longitudeMeters) / 2)
    }

    static func radiusMeters(for region: MKCoordinateRegion) -> Double {
        min(maximumRadiusMeters,
            max(minimumRadiusMeters, visibleRadiusMeters(region) * radiusMultiplier))
    }

    struct Result {
        let places: [PlaceResult]
        let rejectedCount: Int
    }

    /// Applies eligibility for local category/chain searches and for an explicit area search.
    /// Returns the original array unchanged for explicit locality, remote, address and place
    /// searches.
    static func filter(
        _ places: [PlaceResult],
        parsed: ParsedSearchQuery,
        region: MKCoordinateRegion,
        userLocation: GeoPoint?,
        inArea: Bool
    ) -> Result {
        guard !places.isEmpty else { return Result(places: [], rejectedCount: 0) }

        let wideViewport = region.span.latitudeDelta > SearchSpatialAnalyzer.countryScaleLatitudeDelta
        if inArea {
            let kept: [PlaceResult]
            if wideViewport {
                kept = radiusFiltered(places, region: region, userLocation: userLocation)
            } else {
                kept = places.filter {
                    SearchSpatialAnalyzer.contains($0.point, in: region, marginFactor: 1.05)
                }
            }
            return Result(places: kept, rejectedCount: places.count - kept.count)
        }

        guard parsed.intent == .localCategory || parsed.intent == .localChain else {
            return Result(places: places, rejectedCount: 0)
        }
        let kept = radiusFiltered(places, region: region, userLocation: userLocation)
        return Result(places: kept, rejectedCount: places.count - kept.count)
    }

    private static func radiusFiltered(
        _ places: [PlaceResult],
        region: MKCoordinateRegion,
        userLocation: GeoPoint?
    ) -> [PlaceResult] {
        guard let anchor = SearchSpatialAnalyzer.resolveContextAnchor(
            viewport: region, userLocation: userLocation
        ) else { return places }
        let radius = radiusMeters(for: region)
        return places.filter { $0.point.distance(to: anchor) <= radius }
    }
}
