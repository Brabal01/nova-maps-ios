import MapKit
import SwiftUI
import UIKit

@MainActor
struct ExplorerView: View {
    private enum Sheet: String, Identifiable {
        case settings, layers
        var id: String { rawValue }
    }

    let settings: MapSettings
    @State private var map = MapEngine()
    @State private var location = LocationEngine()
    @State private var search = SearchEngine(provider: ApplePlaceSearchProvider())
    @State private var library = LocalLibrary()
    @State private var detail = PlaceDetailService()
    @State private var connectivity = Connectivity()
    @State private var panel = PanelHeight.middle
    @State private var requestedTracking: TrackingMode?
    @State private var sheet: Sheet?
    @State private var showLocationHelp = false
    @FocusState private var searchFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .topTrailing) {
                MapCanvas(engine: map, settings: settings, showLocation: location.access == .allowed,
                          onDrop: { pick(MapSelection(point: $0), focus: false) }, onFeature: openFeature)
                    .ignoresSafeArea(.container, edges: [.top, .horizontal])

                MapControls(heading: map.heading, pitched: map.isPitched, tracking: map.tracking,
                            horizontal: geometry.size.height < 500,
                            onNorth: { feedback(); map.faceNorth() },
                            onPitch: { feedback(); map.togglePitch() },
                            onLayers: { sheet = .layers }, onTracking: changeTracking)
                    .padding(.top, 10)
                    .padding(.trailing, 14)

                statusBanners
                    .frame(maxWidth: 250, alignment: .leading)
                    .padding(.top, 10)
                    .padding(.leading, 14)
                    .padding(.trailing, 76)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                panelContent(availableHeight: geometry.size.height)
            }
        }
        .tint(NovaPalette.accent)
        .onChange(of: location.access) { _, access in
            if access == .allowed {
                if let requestedTracking { map.tracking = requestedTracking }
                requestedTracking = nil
            } else if access != .notRequested {
                map.tracking = .off
                map.hasLocation = false
                map.locationFailed = false
                if requestedTracking != nil { showLocationHelp = true }
                requestedTracking = nil
            }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .settings: SettingsView(settings: settings, library: library)
            case .layers: LayersView(settings: settings)
            }
        }
        .alert("Location access", isPresented: $showLocationHelp) {
            if location.access == .denied, let url = URL(string: UIApplication.openSettingsURLString) {
                Button("Open Settings") { UIApplication.shared.open(url) }
            }
            Button("Done", role: .cancel) {}
        } message: {
            Text(LocalizedStringKey(location.access == .restricted
                 ? "Location access is restricted on this device."
                 : "Allow location access in Settings to use your current position."))
        }
    }

    private var statusBanners: some View {
        VStack(alignment: .leading, spacing: 6) {
            if connectivity.isOffline {
                status("No internet connection", systemImage: "wifi.slash")
            }
            if map.tracking != .off && !map.hasLocation {
                status(map.locationFailed ? "Location unavailable" : "Finding your location",
                       systemImage: map.locationFailed ? "location.slash" : "location")
            }
        }
    }

    private func status(_ title: LocalizedStringKey, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.footnote.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private func panelContent(availableHeight: CGFloat) -> some View {
        VStack(spacing: 0) {
            PanelHandle(height: panel) { newHeight in
                if newHeight == .compact { searchFocused = false }
                resize(newHeight)
            }

            searchBar.padding(.horizontal, 15).padding(.bottom, 10)

            if panel != .compact {
                ScrollView {
                    panelBody.padding(.horizontal, 16).padding(.bottom, 14)
                }
                .scrollDismissesKeyboard(.interactively)
                .defaultScrollAnchor(.top)
                .frame(idealHeight: min(availableHeight * panel.fraction, panel == .middle ? 290 : 560),
                       maxHeight: min(availableHeight * panel.fraction, panel == .middle ? 290 : 560))
            } else if detail.status == .loading || detail.status == .unavailable {
                detailStatus.padding(.horizontal, 16).padding(.bottom, 8)
            }
        }
        .frame(maxWidth: 630)
        .frame(maxWidth: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 27)
                .fill(.regularMaterial)
                .ignoresSafeArea(edges: .bottom)
        }
        .overlay(alignment: .top) {
            RoundedRectangle(cornerRadius: 27)
                .strokeBorder(.primary.opacity(0.10))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private var searchBar: some View {
        @Bindable var search = search
        return HStack(spacing: 9) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(NovaPalette.accent)
                    .accessibilityHidden(true)
                TextField("Search places or coordinates", text: $search.query)
                    .submitLabel(.search)
                    .focused($searchFocused)
                    .onSubmit { submit(search.query) }
                    .onChange(of: searchFocused) { _, focused in
                        if focused {
                            detail.cancel()
                            map.clearSelection()
                            resize(.expanded)
                        }
                    }
                    .onChange(of: search.query) { _, _ in
                        if searchFocused { search.queryChanged(region: map.region) }
                    }
                    .accessibilityIdentifier("placeSearch")
                if !search.query.isEmpty {
                    Button {
                        search.clear()
                        searchFocused = true
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
                }
            }
            .padding(.leading, 12)
            .padding(.trailing, search.query.isEmpty ? 12 : 0)
            .frame(minHeight: 46)
            .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 14))

            Button {
                searchFocused = false
                sheet = .settings
            } label: {
                Image(systemName: "gearshape")
                    .font(.body.weight(.semibold))
                    .frame(width: 46, height: 46)
                    .background(NovaPalette.accent.opacity(0.11), in: RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.plain)
            .foregroundStyle(NovaPalette.accent)
            .accessibilityLabel("Settings")
            .accessibilityIdentifier("openSettings")
        }
    }

    @ViewBuilder
    private var panelBody: some View {
        if let selection = map.selection {
            PlaceDetailView(selection: selection, map: map, library: library, units: settings.units,
                            onClose: { map.clearSelection(); resize(.middle) })
                .id(selection.id)
        } else if detail.status != .idle {
            detailStatus
        } else {
            SearchContents(search: search, library: library, map: map,
                           onSubmit: submit, onCategory: searchCategory,
                           onSuggestion: searchSuggestion, onResult: { pick(MapSelection(point: $0.point, item: $0.item)) },
                           onSavedPin: openSavedPin)
        }
    }

    @ViewBuilder
    private var detailStatus: some View {
        if detail.status == .loading {
            ProgressView("Loading place details").frame(maxWidth: .infinity, alignment: .leading)
        } else if detail.status == .unavailable {
            HStack {
                Label("Place details are unavailable", systemImage: "mappin.slash")
                Spacer()
                Button("Dismiss", systemImage: "xmark") { detail.cancel() }.labelStyle(.iconOnly)
            }
            .font(.subheadline)
            .frame(minHeight: 44)
        }
    }

    private func resize(_ height: PanelHeight) {
        guard panel != height else { return }
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.28)) { panel = height }
    }

    private func feedback() {
        if settings.haptics { UISelectionFeedbackGenerator().selectionChanged() }
    }

    private func changeTracking(_ mode: TrackingMode) {
        feedback()
        if mode == .off {
            requestedTracking = nil
            map.tracking = .off
            return
        }
        switch location.access {
        case .allowed:
            map.tracking = mode
            map.locationFailed = false
        case .notRequested:
            requestedTracking = mode
            location.request()
        case .restricted, .denied:
            showLocationHelp = true
        }
    }

    private func submit(_ query: String) {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        searchFocused = false
        library.record(query)
        if let point = GeoPoint.parse(query) {
            pick(MapSelection(point: point))
        } else {
            search.query = query
            search.run(.text(query), region: map.region)
            resize(.expanded)
        }
    }

    private func searchCategory(_ category: PlaceCategory) {
        searchFocused = false
        search.clear()
        search.run(.category(category), region: map.region)
        resize(.expanded)
    }

    private func searchSuggestion(_ suggestion: PlaceSuggestion) {
        searchFocused = false
        search.run(.suggestion(suggestion), region: map.region)
        resize(.expanded)
    }

    private func pick(_ place: MapSelection, focus: Bool = true) {
        detail.cancel()
        searchFocused = false
        feedback()
        map.select(place, focus: focus)
        resize(.middle)
    }

    private func openFeature(_ feature: MKMapFeatureAnnotation) {
        searchFocused = false
        map.clearSelection()
        resize(.middle)
        detail.resolve(MKMapItemRequest(mapFeatureAnnotation: feature)) { pick($0) }
    }

    private func openSavedPin(_ pin: SavedPin) {
        switch pin.reference {
        case let .coordinate(point):
            pick(MapSelection(point: point, name: pin.name))
        case let .apple(rawID):
            guard let identifier = MKMapItem.Identifier(rawValue: rawID) else { return }
            detail.resolve(MKMapItemRequest(mapItemIdentifier: identifier)) { selection in
                var selection = selection
                selection.name = pin.name
                pick(selection)
            }
        }
    }
}
