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

@MainActor @Observable
final class MapSettings {
    @ObservationIgnored private let defaults: UserDefaults

    var style: MapStyle { didSet { defaults.set(style.rawValue, forKey: "map.style") } }
    var traffic: Bool { didSet { defaults.set(traffic, forKey: "map.traffic") } }
    var terrain: Bool { didSet { defaults.set(terrain, forKey: "map.terrain") } }
    var showPOIs: Bool { didSet { defaults.set(showPOIs, forKey: "map.pois") } }
    var mutedMap: Bool { didSet { defaults.set(mutedMap, forKey: "map.muted") } }
    var appearance: Appearance { didSet { defaults.set(appearance.rawValue, forKey: "map.appearance") } }
    var units: DistanceUnits { didSet { defaults.set(units.rawValue, forKey: "map.units") } }
    var haptics: Bool { didSet { defaults.set(haptics, forKey: "map.haptics") } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        style = defaults.string(forKey: "map.style").flatMap(MapStyle.init(rawValue:)) ?? .standard
        traffic = defaults.object(forKey: "map.traffic") as? Bool ?? false
        terrain = defaults.object(forKey: "map.terrain") as? Bool ?? true
        showPOIs = defaults.object(forKey: "map.pois") as? Bool ?? true
        mutedMap = defaults.object(forKey: "map.muted") as? Bool ?? false
        appearance = defaults.string(forKey: "map.appearance").flatMap(Appearance.init(rawValue:)) ?? .system
        units = defaults.string(forKey: "map.units").flatMap(DistanceUnits.init(rawValue:)) ?? .system
        haptics = defaults.object(forKey: "map.haptics") as? Bool ?? true
    }
}
