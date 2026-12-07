import Foundation

enum ExplorerContext: Hashable {
    case browse, search, place, measurement
}

/// Authoritative application UI state covering all explorer, planner, and navigation screens.
enum AppUIState: Hashable {
    case browse
    case searchActive
    case searchResults
    case placeDetail
    case measurement
    case routePlanning
    case routeAlternatives
    case drivingNavigation
    case walkingNavigation
    case cyclingNavigation
    case transitNavigation
    case freeDrive
    case settings, layers, savedPlaces, transitPlanning

    var showsExplorerMapControls: Bool {
        switch self {
        case .transitPlanning, .browse, .searchResults, .placeDetail, .routePlanning, .routeAlternatives:
            return true
        case .settings, .layers, .savedPlaces, .searchActive, .measurement, .drivingNavigation, .walkingNavigation, .cyclingNavigation, .transitNavigation, .freeDrive:
            return false
        }
    }

    var showsDrivingHUD: Bool {
        self == .drivingNavigation
    }

    var showsRoadIntelligenceOverlays: Bool {
        self == .drivingNavigation || self == .freeDrive
    }
}

struct ExplorerPresentation: Equatable {
    enum Sheet: String, Identifiable {
        case settings, layers, savedPlaces
        var id: String { rawValue }
    }

    private(set) var context: ExplorerContext = .browse
    private(set) var placeReturn: ExplorerContext = .browse
    private(set) var placeReturnHeight: PanelHeight = .compact
    var height: PanelHeight = .compact
    var sheet: Sheet?

    var showsSearchMarkers: Bool {
        context == .search || context == .place && placeReturn == .search
    }

    func resolvedState(searchFocused: Bool, routeOpen: Bool, hasSelectedRoute: Bool, transit: Bool = false) -> AppUIState {
        switch sheet {
        case .settings: return .settings
        case .layers: return .layers
        case .savedPlaces: return .savedPlaces
        case nil: break
        }
        if routeOpen {
            if transit { return .transitPlanning }
            return hasSelectedRoute ? .routeAlternatives : .routePlanning
        }
        switch context {
        case .browse: return .browse
        case .search: return searchFocused ? .searchActive : .searchResults
        case .place: return .placeDetail
        case .measurement: return .measurement
        }
    }

    mutating func beginSearch() {
        context = .search
        height = .expanded
    }

    mutating func submitSearch() {
        context = .search
        // The submitted search lands on the compact result summary, so the map stays visible and
        // the "Show list" control expands the panel to the full list.
        height = .compact
    }

    mutating func selectPlace() {
        guard context != .measurement else { return }
        if context != .place {
            placeReturn = context
            placeReturnHeight = height
        }
        context = .place
        height = .middle
    }

    mutating func closePlace() {
        context = placeReturn
        height = context == .search ? placeReturnHeight : .compact
    }

    mutating func startMeasurement() {
        context = .measurement
        height = .compact
    }

    mutating func endMeasurement(keepPlace: Bool) {
        if keepPlace {
            context = .place
            height = .middle
        } else {
            closePlace()
        }
    }

    mutating func cancelSearch() {
        context = .browse
        placeReturn = .browse
        placeReturnHeight = .compact
        height = .compact
    }
}
