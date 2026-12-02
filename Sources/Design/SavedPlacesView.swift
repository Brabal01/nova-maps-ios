import MapKit
import SwiftUI

@MainActor
struct SavedPlacesSheet: View {
    private enum Filter: String, CaseIterable {
        case all, favorites, shortcuts, history

        var title: LocalizedStringKey {
            switch self {
            case .all: "All"
            case .favorites: "Favorites"
            case .shortcuts: "Home & Work"
            case .history: "Recent searches"
            }
        }
    }

    private enum SortOrder: String, CaseIterable {
        case recent, name

        var title: LocalizedStringKey {
            switch self {
            case .recent: "Sort by recent"
            case .name: "Sort by name"
            }
        }
    }

    private enum DisplayMode: String, CaseIterable {
        case list, map

        var title: LocalizedStringKey {
            switch self {
            case .list: "List view"
            case .map: "Map view"
            }
        }

        var icon: String {
            switch self {
            case .list: "list.bullet"
            case .map: "map"
            }
        }
    }

    let library: LocalLibrary
    let onSelect: (SavedPin) -> Void
    var onNavigate: ((SavedPin) -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var filter: Filter = .all
    @State private var sort: SortOrder = .recent
    @State private var displayMode: DisplayMode = .list

    private var homePin: SavedPin? { library.pins.first { $0.role == .home } }
    private var workPin: SavedPin? { library.pins.first { $0.role == .work } }

    private var filteredPins: [SavedPin] {
        let base: [SavedPin]
        switch filter {
        case .all: base = library.pins
        case .favorites: base = library.pins.filter { $0.role == .favorite }
        case .shortcuts: base = library.pins.filter { $0.role == .home || $0.role == .work }
        case .history: base = []
        }
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let searched = trimmed.isEmpty ? base : base.filter {
            $0.name.localizedCaseInsensitiveContains(trimmed)
        }
        switch sort {
        case .recent: return searched
        case .name: return searched.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
    }

    private var filteredHistory: [String] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return library.history }
        return library.history.filter { $0.localizedCaseInsensitiveContains(trimmed) }
    }

    private var coordinatePins: [(SavedPin, GeoPoint)] {
        filteredPins.compactMap { pin in
            if case let .coordinate(point) = pin.reference { return (pin, point) }
            return nil
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                headerControls
                if displayMode == .map && filter != .history {
                    mapPreview
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            if filter == .all && query.isEmpty {
                                shortcutsRow
                            }
                            if filter == .history {
                                historySection
                            } else if filteredPins.isEmpty {
                                emptyState
                            } else {
                                LazyVStack(spacing: 10) {
                                    ForEach(filteredPins) { pin in
                                        SavedPinCard(pin: pin, onSelect: { onSelect(pin) },
                                                     onNavigate: onNavigate.map { nav in { nav(pin) } },
                                                     onDelete: { library.remove(pin) })
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, NovaLayout.gutter)
                        .padding(.bottom, 24)
                    }
                }
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Saved places")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        ForEach(SortOrder.allCases, id: \.self) { order in
                            Button {
                                sort = order
                            } label: {
                                HStack {
                                    Text(order.title)
                                    if sort == order { Image(systemName: "checkmark") }
                                }
                            }
                        }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                            .font(.subheadline.weight(.semibold))
                    }
                    .accessibilityLabel("Sort")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .tint(NovaPalette.accent)
    }

    private var headerControls: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("Search saved places", text: $query)
                        .textInputAutocapitalization(.never)
                    if !query.isEmpty {
                        Button { query = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .frame(height: 40)
                .novaGlassCard(radius: 14)

                if filter != .history {
                    Button {
                        withAnimation(.snappy(duration: 0.22)) {
                            displayMode = displayMode == .list ? .map : .list
                        }
                    } label: {
                        Image(systemName: displayMode == .list ? "map.fill" : "list.bullet")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(NovaPalette.accent)
                            .frame(width: 40, height: 40)
                            .novaGlassCard(radius: 14)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(LocalizedStringKey(displayMode == .list ? "Map view" : "List view"))
                }
            }
            .padding(.horizontal, NovaLayout.gutter)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Filter.allCases, id: \.self) { option in
                        let selected = filter == option
                        Button {
                            withAnimation(.snappy(duration: 0.2)) {
                                filter = option
                            }
                        } label: {
                            Text(option.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(selected ? Color.white : Color.primary)
                                .padding(.horizontal, 14)
                                .frame(height: 34)
                                .background(selected ? NovaPalette.accent : NovaPalette.card, in: Capsule())
                                .overlay(Capsule().strokeBorder(selected ? Color.clear : NovaPalette.cardBorder, lineWidth: 0.75))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, NovaLayout.gutter)
            }
        }
    }

    private var shortcutsRow: some View {
        HStack(spacing: 10) {
            shortcutCard(role: .home, pin: homePin)
            shortcutCard(role: .work, pin: workPin)
        }
    }

    private func shortcutCard(role: SavedPinRole, pin: SavedPin?) -> some View {
        let tint = pinRoleTint(role)
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: role.symbol)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(tint.gradient, in: Circle())
                Spacer()
                if let pin, let onNavigate {
                    Button {
                        onNavigate(pin)
                    } label: {
                        Image(systemName: "arrow.triangle.turn.up.right.diamond.fill")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                            .frame(width: 32, height: 32)
                            .background(NovaPalette.startGradient, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Directions")
                }
            }
            Text(role.title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.primary)
            if let pin {
                Text(pin.name.isEmpty ? role.title : LocalizedStringKey(pin.name))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            } else {
                Text("Not set")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .novaGlassCard(radius: 18)
        .contentShape(Rectangle())
        .onTapGesture {
            if let pin { onSelect(pin) }
        }
    }

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            if filteredHistory.isEmpty {
                ContentUnavailableView("No recent searches", systemImage: "clock.arrow.circlepath")
                    .padding(.top, 24)
            } else {
                VStack(spacing: 0) {
                    ForEach(filteredHistory, id: \.self) { item in
                        HStack(spacing: 10) {
                            Image(systemName: "clock.arrow.circlepath")
                                .foregroundStyle(.secondary)
                            Text(item)
                                .font(.subheadline.weight(.medium))
                                .lineLimit(1)
                            Spacer()
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        if item != filteredHistory.last {
                            Divider().padding(.leading, 40)
                        }
                    }
                }
                .novaGlassCard(radius: 18)
                Button("Clear search history", role: .destructive) {
                    library.clearHistory()
                }
                .font(.subheadline.weight(.semibold))
                .padding(.top, 4)
            }
        }
    }

    private var mapPreview: some View {
        Group {
            if coordinatePins.isEmpty {
                ContentUnavailableView("No saved places", systemImage: "map")
            } else {
                Map {
                    ForEach(coordinatePins, id: \.0.id) { pin, point in
                        Annotation(pin.name.isEmpty ? "" : pin.name, coordinate: point.coordinate) {
                            Button { onSelect(pin) } label: {
                                Image(systemName: pin.role.symbol)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 32, height: 32)
                                    .background(pinRoleTint(pin.role).gradient, in: Circle())
                                    .shadow(radius: 4)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .padding(.horizontal, NovaLayout.gutter)
                .padding(.bottom, 16)
            }
        }
    }

    private var emptyState: some View {
        ContentUnavailableView("No saved places", systemImage: "bookmark")
            .padding(.top, 28)
    }
}

@MainActor
private struct SavedPinCard: View {
    let pin: SavedPin
    let onSelect: () -> Void
    let onNavigate: (() -> Void)?
    let onDelete: () -> Void

    @State private var snapshot: UIImage?

    var body: some View {
        HStack(spacing: 12) {
            thumbnail
            VStack(alignment: .leading, spacing: 3) {
                savedPinTitle(pin)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(pin.role.title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            if let onNavigate {
                Button(action: onNavigate) {
                    Image(systemName: "arrow.triangle.turn.up.right.diamond.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(NovaPalette.startGradient, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Directions")
            }
            Menu {
                Button("Remove saved place", systemImage: "trash", role: .destructive, action: onDelete)
            } label: {
                Image(systemName: "ellipsis")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 32, height: 36)
            }
        }
        .padding(10)
        .novaGlassCard(radius: 18)
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
        .task(id: pin.id) { await loadSnapshotIfCoordinate() }
    }

    @ViewBuilder
    private var thumbnail: some View {
        let tint = pinRoleTint(pin.role)
        ZStack {
            if let snapshot {
                Image(uiImage: snapshot)
                    .resizable()
                    .scaledToFill()
            } else {
                tint.opacity(0.14)
            }
            Image(systemName: pin.role.symbol)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(tint.gradient, in: Circle())
                .shadow(color: .black.opacity(0.22), radius: 3, y: 1)
        }
        .frame(width: 54, height: 54)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func loadSnapshotIfCoordinate() async {
        guard case let .coordinate(point) = pin.reference else { return }
        let options = MKMapSnapshotter.Options()
        options.region = MKCoordinateRegion(center: point.coordinate,
                                            latitudinalMeters: 700, longitudinalMeters: 700)
        options.size = CGSize(width: 108, height: 108)
        options.preferredConfiguration = MKStandardMapConfiguration(elevationStyle: .realistic)
        let snapshotter = MKMapSnapshotter(options: options)
        if let result = try? await snapshotter.start() {
            snapshot = result.image
        }
    }
}
