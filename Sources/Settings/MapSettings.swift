import Foundation
import Observation
import SwiftUI

enum MapStyle: String, CaseIterable {
    case standard, satellite, hybrid

    var title: LocalizedStringKey {
        switch self {
        case .standard: "Standard"
        case .satellite: "Satellite"
        case .hybrid: "Hybrid"
        }
    }

    var symbol: String {
        switch self {
        case .standard: "map"
        case .satellite: "globe.europe.africa"
        case .hybrid: "square.2.layers.3d"
        }
    }
}

enum Appearance: String, CaseIterable {
    case system, light, dark, scheduled

    var title: LocalizedStringKey {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        case .scheduled: "Automatic night"
        }
    }

    func colorScheme(at date: Date, calendar: Calendar = .autoupdatingCurrent) -> ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        case .scheduled: (7..<19).contains(calendar.component(.hour, from: date)) ? .light : .dark
        }
    }
}

enum DistanceUnits: String, CaseIterable {
    case system, metric, imperial

    var title: LocalizedStringKey {
        switch self {
        case .system: "System"
        case .metric: "Metric"
        case .imperial: "Miles and feet"
        }
    }

    func navigationDistance(meters: Double, locale: Locale) -> String {
        NavigationValueFormatter.distance(meters, units: self, locale: locale)
    }

    func format(meters: Double, locale: Locale) -> String {
        let formatter = MeasurementFormatter()
        formatter.locale = locale
        formatter.unitOptions = .providedUnit
        formatter.unitStyle = .medium
        formatter.numberFormatter.maximumFractionDigits = 1
        let isMetric = self == .metric || (self == .system && locale.measurementSystem == .metric)
        let unit: UnitLength = if isMetric {
            meters >= 1_000 ? .kilometers : .meters
        } else {
            meters >= 1_609.344 ? .miles : .feet
        }
        return formatter.string(from: Measurement(value: meters, unit: UnitLength.meters).converted(to: unit))
    }
}

enum PlaceProviderPreference: String, CaseIterable, Codable, Sendable {
    case automaticHybrid
    case appleMaps
    case photonOSM

    var title: LocalizedStringKey {
        switch self {
        case .automaticHybrid: "Automatic hybrid"
        case .appleMaps: "Apple Maps"
        case .photonOSM: "Photon / OpenStreetMap"
        }
    }

    var subtitle: LocalizedStringKey {
        switch self {
        case .automaticHybrid: "Combines Apple Maps and Photon / OpenStreetMap results with global ranking and safe deduplication."
        case .appleMaps: "Apple Maps search and details only."
        case .photonOSM: "OpenStreetMap search via Photon with automatic Apple Maps fallback."
        }
    }
}

enum POIProviderMode: String, CaseIterable, Codable, Sendable {
    case automaticHybrid
    case appleOnly
    case openDataOnly
    case off

    var title: LocalizedStringKey {
        switch self {
        case .automaticHybrid: "Automatic hybrid"
        case .appleOnly: "Apple Maps"
        case .openDataOnly: "OpenStreetMap"
        case .off: "Off"
        }
    }
}

enum BasemapProviderMode: String, CaseIterable, Codable, Sendable {
    case appleMapKit

    var title: LocalizedStringKey {
        switch self {
        case .appleMapKit: "Apple MapKit"
        }
    }
}

enum MapOrientationMode: String, CaseIterable, Codable, Sendable {
    case northUp
    case headingUp
    case courseUp

    var title: LocalizedStringKey {
        switch self {
        case .northUp: "North Up"
        case .headingUp: "Heading Up"
        case .courseUp: "Course Up"
        }
    }

    var symbol: String {
        switch self {
        case .northUp: "safari"
        case .headingUp: "location.north.line.fill"
        case .courseUp: "location.north.fill"
        }
    }
}

@MainActor @Observable
final class MapSettings {
    @ObservationIgnored private let defaults: UserDefaults

    var style: MapStyle { didSet { defaults.set(style.rawValue, forKey: "map.style") } }
    /// Controls traffic display on surrounding roads outside the planned/active route.
    var traffic: Bool { didSet { defaults.set(traffic, forKey: "map.traffic") } }
    /// Independent public-transport stop layer. Off by default; it never requests stops while hidden.
    var transitLayer: Bool { didSet { defaults.set(transitLayer, forKey: "map.transit.layer") } }
    /// Controls integrated traffic visualization directly on the planned and active route (independent of `traffic`).
    var integrateTrafficIntoRoute: Bool { didSet { defaults.set(integrateTrafficIntoRoute, forKey: "map.traffic.routeIntegrated") } }
    var showTrafficIncidents: Bool { didSet { defaults.set(showTrafficIncidents, forKey: "map.traffic.incidents") } }
    var showTrafficDelays: Bool { didSet { defaults.set(showTrafficDelays, forKey: "map.traffic.delays") } }
    var autoTrafficInDriving: Bool { didSet { defaults.set(autoTrafficInDriving, forKey: "map.traffic.autoDriving") } }
    /// Explicit user-controllable toggle for Apple Native Traffic translucent fallback when no structured
    /// per-segment feed covers the route (OFF by default in V6.3 so driving routes render solid blue).
    var appleNativeTrafficFallback: Bool {
        didSet {
            defaults.set(appleNativeTrafficFallback, forKey: "map.traffic.appleFallback")
            if !isInitializing {
                defaults.set(true, forKey: "map.traffic.appleFallback.userConfigured")
            }
        }
    }
    @ObservationIgnored private var isInitializing = true
    var terrain: Bool { didSet { defaults.set(terrain, forKey: "map.terrain") } }
    var showPOIs: Bool { didSet { defaults.set(showPOIs, forKey: "map.pois") } }
    var mutedMap: Bool { didSet { defaults.set(mutedMap, forKey: "map.muted") } }
    var appearance: Appearance { didSet { defaults.set(appearance.rawValue, forKey: "map.appearance") } }
    var units: DistanceUnits { didSet { defaults.set(units.rawValue, forKey: "map.units") } }
    var haptics: Bool { didSet { defaults.set(haptics, forKey: "map.haptics") } }
    var searchProvider: PlaceProviderPreference { didSet { defaults.set(searchProvider.rawValue, forKey: "search.provider") } }
    var poiProvider: POIProviderMode { didSet { defaults.set(poiProvider.rawValue, forKey: "search.poiMode") } }
    /// Separate opt-in flag for third-party place detail enrichment (never inferred from `searchProvider`).
    /// Temporarily suspended in V6.1 until V6.4 entity matching reconstruction.
    var externalPlaceEnrichmentEnabled: Bool { didSet { defaults.set(externalPlaceEnrichmentEnabled, forKey: "search.externalEnrichment.enabled") } }
    var basemapProvider: BasemapProviderMode { didSet { defaults.set(basemapProvider.rawValue, forKey: "map.basemapProvider") } }
    var lowDataMode: Bool { didSet { defaults.set(lowDataMode, forKey: "data.lowDataMode") } }
    /// Per-context map orientation preferences (persisted independently per transport mode).
    var browseOrientation: MapOrientationMode { didSet { defaults.set(browseOrientation.rawValue, forKey: "map.orientation.browse") } }
    var walkingOrientation: MapOrientationMode { didSet { defaults.set(walkingOrientation.rawValue, forKey: "map.orientation.walking") } }
    var drivingOrientation: MapOrientationMode { didSet { defaults.set(drivingOrientation.rawValue, forKey: "map.orientation.driving") } }
    var cyclingOrientation: MapOrientationMode { didSet { defaults.set(cyclingOrientation.rawValue, forKey: "map.orientation.cycling") } }
    var freeDriveOrientation: MapOrientationMode { didSet { defaults.set(freeDriveOrientation.rawValue, forKey: "map.orientation.freeDrive") } }
    #if DEBUG
    var debugTrafficPreview: Bool { didSet { defaults.set(debugTrafficPreview, forKey: "debug.traffic.preview") } }
    #endif

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        style = defaults.string(forKey: "map.style").flatMap(MapStyle.init(rawValue:)) ?? .standard
        traffic = defaults.object(forKey: "map.traffic") as? Bool ?? false
        transitLayer = defaults.object(forKey: "map.transit.layer") as? Bool ?? false
        integrateTrafficIntoRoute = defaults.object(forKey: "map.traffic.routeIntegrated") as? Bool ?? true
        showTrafficIncidents = defaults.object(forKey: "map.traffic.incidents") as? Bool ?? true
        showTrafficDelays = defaults.object(forKey: "map.traffic.delays") as? Bool ?? true
        autoTrafficInDriving = defaults.object(forKey: "map.traffic.autoDriving") as? Bool ?? true
        let fallbackMigrated = defaults.bool(forKey: "map.traffic.appleFallback.v63Migrated")
        let fallbackUserConfigured = defaults.bool(forKey: "map.traffic.appleFallback.userConfigured")
        if !fallbackMigrated && !fallbackUserConfigured {
            appleNativeTrafficFallback = false
            defaults.set(false, forKey: "map.traffic.appleFallback")
            defaults.set(true, forKey: "map.traffic.appleFallback.v63Migrated")
        } else {
            appleNativeTrafficFallback = defaults.object(forKey: "map.traffic.appleFallback") as? Bool ?? false
        }
        terrain = defaults.object(forKey: "map.terrain") as? Bool ?? true
        showPOIs = defaults.object(forKey: "map.pois") as? Bool ?? true
        mutedMap = defaults.object(forKey: "map.muted") as? Bool ?? false
        appearance = defaults.string(forKey: "map.appearance").flatMap(Appearance.init(rawValue:)) ?? .system
        units = defaults.string(forKey: "map.units").flatMap(DistanceUnits.init(rawValue:)) ?? .system
        haptics = defaults.object(forKey: "map.haptics") as? Bool ?? true
        // SEC-001: retire the unofficial Google web transport. A stored experimental preference
        // migrates to the supported keyless hybrid provider and the retired raw value is replaced.
        let storedSearchProvider = defaults.string(forKey: "search.provider")
        if storedSearchProvider == "googlePlaces" {
            searchProvider = .automaticHybrid
            defaults.set(PlaceProviderPreference.automaticHybrid.rawValue, forKey: "search.provider")
        } else {
            searchProvider = storedSearchProvider.flatMap(PlaceProviderPreference.init(rawValue:)) ?? .automaticHybrid
        }
        poiProvider = defaults.string(forKey: "search.poiMode").flatMap(POIProviderMode.init(rawValue:)) ?? .automaticHybrid
        externalPlaceEnrichmentEnabled = defaults.object(forKey: "search.externalEnrichment.enabled") as? Bool ?? false
        basemapProvider = defaults.string(forKey: "map.basemapProvider").flatMap(BasemapProviderMode.init(rawValue:)) ?? .appleMapKit
        lowDataMode = defaults.object(forKey: "data.lowDataMode") as? Bool ?? false
        browseOrientation = defaults.string(forKey: "map.orientation.browse").flatMap(MapOrientationMode.init(rawValue:)) ?? .northUp
        walkingOrientation = defaults.string(forKey: "map.orientation.walking").flatMap(MapOrientationMode.init(rawValue:)) ?? .northUp
        drivingOrientation = defaults.string(forKey: "map.orientation.driving").flatMap(MapOrientationMode.init(rawValue:)) ?? .courseUp
        cyclingOrientation = defaults.string(forKey: "map.orientation.cycling").flatMap(MapOrientationMode.init(rawValue:)) ?? .courseUp
        freeDriveOrientation = defaults.string(forKey: "map.orientation.freeDrive").flatMap(MapOrientationMode.init(rawValue:)) ?? .courseUp
        #if DEBUG
        debugTrafficPreview = defaults.object(forKey: "debug.traffic.preview") as? Bool ?? false
        #endif
        isInitializing = false
    }

    func resetToDefaults() {
        style = .standard
        traffic = false
        integrateTrafficIntoRoute = true
        showTrafficIncidents = true
        showTrafficDelays = true
        autoTrafficInDriving = true
        isInitializing = true
        appleNativeTrafficFallback = false
        defaults.set(false, forKey: "map.traffic.appleFallback.userConfigured")
        isInitializing = false
        terrain = true
        showPOIs = true
        mutedMap = false
        appearance = .system
        units = .system
        haptics = true
        searchProvider = .automaticHybrid
        poiProvider = .automaticHybrid
        externalPlaceEnrichmentEnabled = false
        basemapProvider = .appleMapKit
        lowDataMode = false
        browseOrientation = .northUp
        walkingOrientation = .northUp
        drivingOrientation = .courseUp
        cyclingOrientation = .courseUp
        freeDriveOrientation = .courseUp
        #if DEBUG
        debugTrafficPreview = false
        #endif
    }

    func orientation(for mode: RouteMode?, freeDrive: Bool = false) -> MapOrientationMode {
        if freeDrive { return freeDriveOrientation }
        guard let mode else { return browseOrientation }
        switch mode {
        case .walking: return walkingOrientation
        case .driving: return drivingOrientation
        case .cycling: return cyclingOrientation
        case .transit: return browseOrientation
        }
    }

    func setOrientation(_ orientation: MapOrientationMode, for mode: RouteMode?, freeDrive: Bool = false) {
        if freeDrive {
            freeDriveOrientation = orientation
            return
        }
        guard let mode else {
            browseOrientation = orientation
            return
        }
        switch mode {
        case .walking: walkingOrientation = orientation
        case .driving: drivingOrientation = orientation
        case .cycling: cyclingOrientation = orientation
        case .transit: browseOrientation = orientation
        }
    }

    @discardableResult
    func toggleOrientation(for mode: RouteMode?, freeDrive: Bool = false) -> MapOrientationMode {
        let current = orientation(for: mode, freeDrive: freeDrive)
        let next: MapOrientationMode
        if freeDrive || mode == .driving || mode == .cycling {
            next = current == .northUp ? .courseUp : .northUp
        } else {
            next = current == .northUp ? .headingUp : .northUp
        }
        setOrientation(next, for: mode, freeDrive: freeDrive)
        return next
    }
}
