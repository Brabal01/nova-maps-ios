enum ExplorerContext: Hashable {
    case browse, search, place, measurement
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

    mutating func beginSearch() {
        context = .search
        height = .expanded
    }

    mutating func submitSearch() {
        context = .search
        height = .middle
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
