import SwiftUI

enum PanelHeight: Int, Equatable {
    case compact, middle, expanded

    /// The collapsed Home position keeps the drag handle plus one short contextual row.
    /// It has to stay low so the map remains the dominant surface.
    static let compactHomeContentHeight: CGFloat = 32

    /// Vertical room reserved for the mandatory panel header (drag handle and context row).
    static let headerReserve: CGFloat = 44

    var description: LocalizedStringKey {
        switch self {
        case .compact: "Compact"
        case .middle: "Half height"
        case .expanded: "Expanded"
        }
    }

    func contentHeight(in available: CGFloat, editing: Bool, results: Bool = false) -> CGFloat {
        contentHeight(in: available, editing: editing, results: results, home: false, place: false, routePreview: false)
    }

    func contentHeight(
        in available: CGFloat,
        editing: Bool,
        results: Bool = false,
        home: Bool = false,
        place: Bool = false,
        routePreview: Bool = false
    ) -> CGFloat {
        guard available.isFinite, available > 0 else { return 0 }
        let safeAvailable = max(0, available - 115)
        switch self {
        case .compact:
            if home { return Self.compactHomeContentHeight }
            if results { return 58 }
            return 0
        case .middle:
            if editing {
                return max(88, min(safeAvailable * 0.68, 280))
            }
            if home { return max(280, min(available * 0.50, 420)) }
            if place { return max(320, min(available * 0.50, 440)) }
            if routePreview { return max(270, min(available * 0.40, 355)) }
            return results ? max(240, min(available * 0.39, 340)) : min(safeAvailable * 0.46, 330)
        case .expanded:
            if editing {
                // `available` already excludes the keyboard via SwiftUI's native keyboard safe area.
                let headerAndTopMargin: CGFloat = available < 320 ? 104 : 124
                return max(88, min(available - headerAndTopMargin, available * 0.86))
            }
            return min(safeAvailable * 0.74, 580)
        }
    }

    /// Ordered panel detents for one context.
    ///
    /// `PanelDrag.bounds` derives the draggable range from this list, so the list must never
    /// descend. A short viewport (landscape on iPhone 14) used to produce `[220, 280, 192]`,
    /// which froze the drag range to a single point and left the panel stuck half collapsed.
    /// The sequence is therefore clamped to be monotonically non-decreasing and to fit the
    /// available height including the mandatory header.
    static func detents(
        in available: CGFloat,
        editing: Bool,
        results: Bool = false,
        home: Bool = false,
        place: Bool = false,
        routePreview: Bool = false
    ) -> [CGFloat] {
        let compact = PanelHeight.compact.contentHeight(in: available, editing: editing, results: results,
                                                        home: home, place: place, routePreview: routePreview)
        let middle = PanelHeight.middle.contentHeight(in: available, editing: editing, results: results,
                                                      home: home, place: place, routePreview: routePreview)
        let expanded = PanelHeight.expanded.contentHeight(in: available, editing: editing, results: results,
                                                          home: home, place: place, routePreview: routePreview)
        let ceiling = available.isFinite && available > 0
            ? max(0, available - PanelHeight.headerReserve)
            : max(compact, middle, expanded)
        let orderedMiddle = max(compact, middle)
        let orderedExpanded = max(orderedMiddle, expanded)
        return [
            min(compact, ceiling),
            min(orderedMiddle, ceiling),
            min(orderedExpanded, ceiling)
        ]
    }

    func moved(_ step: Int) -> PanelHeight {
        PanelHeight(rawValue: min(Self.expanded.rawValue, max(Self.compact.rawValue, rawValue + step))) ?? self
    }
}

struct PanelHandle: View {
    let height: PanelHeight
    let onChange: (PanelHeight) -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button {
            onChange(height == .expanded ? .compact : height.moved(1))
        } label: {
            Capsule()
                .fill(scheme == .dark ? NovaPalette.textSecondary.opacity(0.50) : Color.secondary.opacity(0.38))
                .frame(width: 40, height: 4.5)
                .frame(maxWidth: .infinity, minHeight: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Map panel height")
        .accessibilityValue(Text(height.description))
        .accessibilityAdjustableAction {
            switch $0 {
            case .increment: onChange(height.moved(1))
            case .decrement: onChange(height.moved(-1))
            @unknown default: break
            }
        }
        .accessibilityAction(named: Text("Expand panel")) {
            onChange(height.moved(1))
        }
        .accessibilityAction(named: Text("Collapse panel")) {
            onChange(height.moved(-1))
        }
        .accessibilityIdentifier("panelHandle")
    }
}

struct TrafficCoverageLabel: View {
    let availability: RouteTrafficSnapshot.Availability

    var body: some View {
        Label(availability.title, systemImage: availability == .available ? "car.fill" : "info.circle")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(NovaPalette.textPrimary)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .novaGlassPill()
            .accessibilityIdentifier("routeTrafficAvailability")
    }
}

struct TrafficAttributionLabel: View {
    let attribution: String

    var body: some View {
        Text(verbatim: attribution)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(NovaPalette.textSecondary)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .novaGlassPill()
            .accessibilityIdentifier("trafficAttribution")
    }
}

/// Minimalist circular compass button that always reflects true North
/// and switches map orientation with a single tap (never using dropdown menus).
struct CompassControlButton: View {
    let mapHeading: Double
    let orientation: MapOrientationMode
    var size: CGFloat = 44
    var embedded = false
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isRotatedAwayFromNorth: Bool {
        let normalized = NavigationMath.angle(mapHeading)
        return min(normalized, 360 - normalized) > 6
    }

    private var isDynamicMode: Bool {
        orientation != .northUp
    }

    var body: some View {
        Button(action: action) {
            let needle = ZStack {
                if isDynamicMode {
                    Circle()
                        .strokeBorder(NovaPalette.accent.opacity(0.65), lineWidth: 1.5)
                        .frame(width: size - 4, height: size - 4)
                }
                VStack(spacing: 1) {
                    TriangleNeedle()
                        .fill(NovaPalette.critical)
                        .frame(width: 7, height: 11)
                    TriangleNeedle()
                        .fill(Color.secondary.opacity(0.6))
                        .frame(width: 7, height: 11)
                        .rotationEffect(.degrees(180))
                }
                .rotationEffect(.degrees(-mapHeading))
                .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: mapHeading)

                Circle()
                    .fill(isDynamicMode ? NovaPalette.accent : Color.primary.opacity(0.75))
                    .frame(width: 4, height: 4)
            }
            if embedded {
                needle.frame(width: size, height: size).contentShape(Rectangle())
            } else {
                needle.novaGlassCircle(size: size)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(LocalizedStringKey(isRotatedAwayFromNorth && orientation == .northUp ? "Orient north" : "Map orientation"))
        .accessibilityValue(Text(orientation.title))
        .accessibilityIdentifier("mapCompassButton")
    }
}

private struct TriangleNeedle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

struct MapLocationButton: View {
    let tracking: TrackingMode
    var waitingForLocation: Bool = false
    let onTracking: (TrackingMode) -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Menu {
            Button {
                onTracking(tracking == .off ? .position : .off)
            } label: {
                Label(LocalizedStringKey(tracking == .off ? "Follow my location" : "Stop following"),
                      systemImage: tracking == .off ? "location.fill" : "location.slash")
            }
            Button("Follow compass heading", systemImage: "location.north.line") { onTracking(.compass) }
            Button("Follow direction of travel", systemImage: "location.north.line.fill") { onTracking(.course) }
        } label: {
            Image(systemName: trackingIcon)
                .font(.body.weight(.semibold))
                .foregroundStyle(tracking == .off ? NovaPalette.accent : (scheme == .dark ? NovaPalette.mintAccent : NovaPalette.accent))
                .novaGlassCircle(size: 48)
        } primaryAction: {
            onTracking(tracking == .off ? .position : .off)
        }
        .accessibilityLabel("My location")
        .accessibilityValue(Text(LocalizedStringKey(
            waitingForLocation ? "Waiting for location"
                : (tracking == .off ? "Not following" : "Following")
        )))
        .accessibilityIdentifier("mapLocationButton")
    }

    private var trackingIcon: String {
        switch tracking {
        case .off: "location.fill"
        case .position: "location.fill"
        case .compass: "location.north.line"
        case .course: "location.north.line.fill"
        }
    }
}

struct MapControls: View {
    let heading: Double
    var orientation: MapOrientationMode = .northUp
    let horizontal: Bool
    let onNorth: () -> Void
    let onLayers: () -> Void

    private var compassRelevant: Bool {
        let normalized = NavigationMath.angle(heading)
        return min(normalized, 360 - normalized) > 6 || orientation != .northUp
    }

    var body: some View {
        let groupLayout = horizontal ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
        groupLayout {
            Button(action: onLayers) {
                Image(systemName: "square.3.layers.3d")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(NovaPalette.textPrimary)
                    .novaHitTarget()
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Map layers")
            .accessibilityIdentifier("mapLayersButton")

            if compassRelevant {
                dividerLine
                CompassControlButton(mapHeading: heading, orientation: orientation,
                                     embedded: true, action: onNorth)
            }
        }
        .novaSurface(floatingControl: true, radius: 22)
    }

    @ViewBuilder
    private var dividerLine: some View {
        if horizontal {
            Rectangle().fill(NovaPalette.cardBorder).frame(width: 0.75, height: 22)
        } else {
            Rectangle().fill(NovaPalette.cardBorder).frame(width: 24, height: 0.75)
        }
    }
}

// MARK: - Unified Sliding Map Layers Sheet (Krok 5, Light & Dark)

@MainActor
struct FloatingLayersPanel: View {
    @Bindable var settings: MapSettings
    var showsTrafficControl = true
    var navigation: NavigationSettings?
    var radar: RadarLayerStore? = nil
    var transit: TransitLayerStore? = nil
    var trafficSummary: String? = nil
    var isPitched: Bool = false
    var onTogglePitch: (() -> Void)? = nil
    var onZoomInForRadar: (() -> Void)? = nil
    var onRefreshRadar: (() -> Void)? = nil
    var onRefreshTransit: (() -> Void)? = nil
    let onClose: () -> Void
    @State private var showRadarConsent = false
    @State private var showCoverageDetails = false
    @Environment(\.colorScheme) private var scheme

    private var activeTint: Color {
        scheme == .dark ? NovaPalette.mintAccent : NovaPalette.accent
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Capsule()
                .fill(scheme == .dark ? NovaPalette.textSecondary.opacity(0.45) : Color.secondary.opacity(0.35))
                .frame(width: 40, height: 4.5)
                .frame(maxWidth: .infinity)
                .padding(.top, 2)
                .accessibilityHidden(true)

            HStack {
                Text("Map layers")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(NovaPalette.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button(action: onClose) {
                    Text("Close")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(NovaPalette.textPrimary)
                        .padding(.horizontal, 14)
                        .frame(minWidth: 44, minHeight: 44)
                        .background(NovaPalette.inset, in: Capsule())
                        .overlay(Capsule().strokeBorder(NovaPalette.cardBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close layers")
                .accessibilityIdentifier("closeLayersPanel")
            }

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    // Map style cards: Standard / Satellite / Hybrid
                    HStack(spacing: 10) {
                        ForEach(MapStyle.allCases, id: \.self) { style in
                            MapStylePreviewCard(style: style, selected: settings.style == style) {
                                NovaHaptics.selection(enabled: settings.haptics)
                                withAnimation(.snappy(duration: 0.24)) {
                                    settings.style = style
                                }
                            }
                        }
                    }

                    // Display section
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Display")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(NovaPalette.textSecondary)
                            .accessibilityAddTraits(.isHeader)

                        VStack(spacing: 8) {
                            if let onTogglePitch {
                                layerToggleRow(
                                    title: "3D view",
                                    subtitle: nil,
                                    icon: "cube.fill",
                                    tint: activeTint,
                                    isOn: Binding(get: { isPitched }, set: { _ in onTogglePitch() })
                                )
                                .accessibilityIdentifier("mapPitchToggle")
                            }
                            layerToggleRow(
                                title: "Terrain",
                                subtitle: nil,
                                icon: "mountain.2.fill",
                                tint: .green,
                                isOn: $settings.terrain
                            )
                            if settings.style != .satellite {
                                layerToggleRow(
                                    title: "Points of Interest",
                                    subtitle: nil,
                                    icon: "mappin.and.ellipse",
                                    tint: NovaPalette.favoritePink,
                                    isOn: $settings.showPOIs
                                )
                            }
                            if settings.style == .standard {
                                layerToggleRow(
                                    title: "Muted map",
                                    subtitle: nil,
                                    icon: "circle.lefthalf.filled",
                                    tint: NovaPalette.accentViolet,
                                    isOn: $settings.mutedMap
                                )
                            }
                        }
                    }

                    // Data layers section (exact order: Radars, Surrounding traffic, Transit stops)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Data layers")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(NovaPalette.textSecondary)
                            .accessibilityAddTraits(.isHeader)

                        VStack(spacing: 8) {
                            if let navigation {
                                @Bindable var navigation = navigation
                                layerToggleRow(
                                    title: "Radars",
                                    subtitle: radar?.statusTitle,
                                    icon: "camera.fill",
                                    tint: .orange,
                                    isOn: Binding(
                                        get: { navigation.road.radarMapEnabled },
                                        set: { enabled in
                                            if enabled && !navigation.road.allowsRadarMapData {
                                                showRadarConsent = true
                                            } else {
                                                navigation.road.radarMapEnabled = enabled
                                            }
                                        }
                                    )
                                )
                                .accessibilityIdentifier("radarLayerToggle")
                            }

                            if showsTrafficControl {
                                layerToggleRow(
                                    title: "Surrounding traffic",
                                    subtitle: nil,
                                    icon: "car.2.fill",
                                    tint: .orange,
                                    isOn: $settings.traffic
                                )
                            }

                            layerToggleRow(
                                title: "Route traffic",
                                subtitle: nil,
                                icon: "road.lanes.curved.right",
                                tint: activeTint,
                                isOn: $settings.integrateTrafficIntoRoute
                            )

                            layerToggleRow(
                                title: "Transit stops",
                                subtitle: settings.transitLayer ? transit?.statusTitle : nil,
                                icon: "tram.fill",
                                tint: NovaPalette.mintAccent,
                                isOn: $settings.transitLayer
                            )
                            .accessibilityIdentifier("transitLayerToggle")
                        }
                    }

                    if radar != nil || transit != nil || trafficSummary != nil {
                        viewportCoverageSection
                    }
                }
                .padding(.bottom, 8)
            }
            .frame(maxHeight: 460)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 16)
        .frame(maxWidth: 520)
        .novaGlassSheet(topCornersOnly: true, radius: NovaLayout.panelRadius)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("floatingLayersPanel")
        .alert("Radar cameras on map", isPresented: $showRadarConsent) {
            Button("Allow radar data") {
                navigation?.road.radarMapConsent = true
                navigation?.road.radarMapEnabled = true
            }
            Button("Not now", role: .cancel) {}
        } message: {
            Text("To load mapped cameras, Nova Maps sends an approximate map area to Overpass. Devices mapped in OpenStreetMap will be shown on the map.")
        }
    }

    /// Read-only summary of already-loaded viewport layer snapshots (zero new network calls on open).
    private var viewportCoverageSection: some View {
        DisclosureGroup(isExpanded: $showCoverageDetails) {
            VStack(alignment: .leading, spacing: 10) {
                if let radar {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Label("Radars", systemImage: "camera.fill")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(NovaPalette.textPrimary)
                            Spacer()
                            if radar.isEnabled && radar.hasConsent && !radar.visibleMarkers.isEmpty {
                                Text("\(radar.visibleMarkers.count)")
                                    .font(.caption.weight(.bold).monospacedDigit())
                                    .foregroundStyle(activeTint)
                            }
                        }
                        Text(radar.statusTitle)
                            .font(.caption)
                            .foregroundStyle(NovaPalette.textSecondary)
                        if let updated = radar.sourceUpdatedAt, radar.isEnabled, radar.hasConsent {
                            Text("Data from \(updated.formatted(date: .abbreviated, time: .shortened))")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                        if radar.isEnabled && radar.hasConsent {
                            Text("Source: \(radar.diagnostics.source)")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                        radarRecoveryAction(for: radar)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(NovaPalette.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                if let transit, settings.transitLayer {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Label("Transit stops", systemImage: "tram.fill")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(NovaPalette.textPrimary)
                            Spacer()
                            Text("\(transit.visibleStops.count)")
                                .font(.caption.weight(.bold).monospacedDigit())
                                .foregroundStyle(activeTint)
                        }
                        Text(transit.statusTitle)
                            .font(.caption)
                            .foregroundStyle(NovaPalette.textSecondary)
                        Text("Source: Transitous")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                        if let onRefreshTransit {
                            Button("Refresh", action: onRefreshTransit)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(activeTint)
                                .padding(.top, 2)
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(NovaPalette.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Label("Waze", systemImage: "car.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(NovaPalette.textPrimary)
                        Spacer()
                    }
                    Text("Waze alerts are not available here")
                        .font(.caption)
                        .foregroundStyle(NovaPalette.textSecondary)
                    Text("Opening a destination in Waze works. In-app Waze alerts need an authorised partner feed, which Nova Maps does not have.")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(NovaPalette.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityIdentifier("layersCoverageWaze")

                if let trafficSummary, settings.traffic || settings.integrateTrafficIntoRoute {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("Traffic", systemImage: "car.2.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(NovaPalette.textPrimary)
                        Text(trafficSummary)
                            .font(.caption)
                            .foregroundStyle(NovaPalette.textSecondary)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(NovaPalette.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
            .padding(.top, 6)
        } label: {
            Label("Coverage and sources", systemImage: "info.circle")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(NovaPalette.textPrimary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(NovaPalette.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(NovaPalette.cardBorder, lineWidth: 1))
        .accessibilityIdentifier("layersCoverageDisclosure")
    }

    @ViewBuilder
    private func radarRecoveryAction(for store: RadarLayerStore) -> some View {
        switch store.state {
        case .consentRequired:
            Button("Allow radar data") { showRadarConsent = true }
                .font(.caption.weight(.semibold))
                .foregroundStyle(activeTint)
                .padding(.top, 2)
        case .zoomIn:
            if let onZoomInForRadar {
                Button("Zoom in", action: onZoomInForRadar)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(activeTint)
                    .padding(.top, 2)
            }
        case .unavailable:
            if let onRefreshRadar {
                Button("Try again", action: onRefreshRadar)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(activeTint)
                    .padding(.top, 2)
            }
        case .stale, .available, .partial, .empty:
            if let onRefreshRadar {
                Button("Refresh", action: onRefreshRadar)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(activeTint)
                    .padding(.top, 2)
            }
        case .disabled, .idle, .loading, .regionRestricted, .regionUnknown:
            EmptyView()
        }
    }

    private func layerToggleRow(
        title: LocalizedStringKey,
        subtitle: String?,
        icon: String,
        tint: Color,
        isOn: Binding<Bool>
    ) -> some View {
        Button {
            NovaHaptics.selection(enabled: settings.haptics)
            withAnimation(.snappy(duration: 0.2)) {
                isOn.wrappedValue.toggle()
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isOn.wrappedValue ? (scheme == .dark ? NovaPalette.mintOnFill : Color.white) : tint)
                    .frame(width: 32, height: 32)
                    .background(isOn.wrappedValue ? (scheme == .dark ? NovaPalette.mintAccent : tint) : tint.opacity(0.16),
                                in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(NovaPalette.textPrimary)
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(NovaPalette.textSecondary)
                            .lineLimit(2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                NovaSwitchIndicator(isOn: isOn.wrappedValue, activeTint: activeTint)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(minHeight: 48)
            .background(NovaPalette.card, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .strokeBorder(isOn.wrappedValue ? activeTint.opacity(0.45) : NovaPalette.cardBorder, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn.wrappedValue ? .isSelected : [])
        .accessibilityValue(Text(LocalizedStringKey(isOn.wrappedValue ? "On" : "Off")))
    }
}

struct NovaSwitchIndicator: View {
    let isOn: Bool
    let activeTint: Color
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack(alignment: isOn ? .trailing : .leading) {
            Capsule()
                .fill(isOn ? activeTint : (scheme == .dark ? Color.white.opacity(0.18) : Color.secondary.opacity(0.24)))
                .frame(width: 48, height: 28)
            Circle()
                .fill(Color.white)
                .shadow(color: .black.opacity(0.18), radius: 2, y: 1)
                .frame(width: 24, height: 24)
                .padding(2)
        }
    }
}

struct MapStylePreviewCard: View {
    let style: MapStyle
    let selected: Bool
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme

    private var highlightColor: Color {
        scheme == .dark ? NovaPalette.mintAccent : NovaPalette.accent
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(previewGradient)
                    previewArtwork
                    if selected {
                        VStack {
                            Spacer()
                            HStack {
                                Spacer()
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.caption.bold())
                                    .foregroundStyle(scheme == .dark ? NovaPalette.mintOnFill : .white, highlightColor)
                                    .padding(6)
                            }
                        }
                    }
                }
                .frame(height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(selected ? highlightColor : NovaPalette.cardBorder,
                                      lineWidth: selected ? 2.5 : 1)
                )

                Text(style.title)
                    .font(.caption.weight(selected ? .bold : .semibold))
                    .foregroundStyle(selected ? highlightColor : NovaPalette.textPrimary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(NovaPressButtonStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("mapStyle.\(style.rawValue)")
    }

    private var previewGradient: LinearGradient {
        switch style {
        case .standard:
            LinearGradient(colors: [Color(red: 0.86, green: 0.93, blue: 0.86), Color(red: 0.78, green: 0.87, blue: 0.96)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        case .satellite:
            LinearGradient(colors: [Color(red: 0.13, green: 0.25, blue: 0.21), Color(red: 0.09, green: 0.18, blue: 0.26)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        case .hybrid:
            LinearGradient(colors: [Color(red: 0.16, green: 0.27, blue: 0.24), Color(red: 0.15, green: 0.24, blue: 0.36)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }

    @ViewBuilder
    private var previewArtwork: some View {
        switch style {
        case .standard:
            ZStack {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 46))
                    path.addCurve(to: CGPoint(x: 96, y: 18), control1: CGPoint(x: 32, y: 44), control2: CGPoint(x: 56, y: 12))
                }
                .stroke(Color.white, lineWidth: 5)
                Path { path in
                    path.move(to: CGPoint(x: 16, y: 0))
                    path.addLine(to: CGPoint(x: 52, y: 64))
                }
                .stroke(Color(red: 0.98, green: 0.82, blue: 0.28), lineWidth: 3)
                Image(systemName: "map.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(NovaPalette.accent)
            }
        case .satellite:
            ZStack {
                Circle().fill(Color.green.opacity(0.28)).frame(width: 44, height: 44).offset(x: -16, y: 10)
                Circle().fill(Color.teal.opacity(0.24)).frame(width: 36, height: 36).offset(x: 18, y: -10)
                Image(systemName: "globe.europe.africa.fill")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.9))
            }
        case .hybrid:
            ZStack {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 42))
                    path.addLine(to: CGPoint(x: 96, y: 20))
                }
                .stroke(Color(red: 0.98, green: 0.82, blue: 0.28).opacity(0.85), lineWidth: 2.5)
                Image(systemName: "square.2.layers.3d.top.filled")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
            }
        }
    }
}
