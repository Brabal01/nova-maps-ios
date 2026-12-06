import MapKit
import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct SavedPlacesSheet: View {
    private enum Filter: Hashable {
        case all, favorites, shortcuts, history, collection(UUID)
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
    }

    private enum ActiveSheet: Identifiable {
        case newCollection
        case editCollection(SavedCollection)
        case editPin(SavedPin)
        case importPreview(Data, LibraryImportPreview)
        case backups

        var id: String {
            switch self {
            case .newCollection: "newCollection"
            case let .editCollection(c): "editCollection-\(c.id.uuidString)"
            case let .editPin(p): "editPin-\(p.id.uuidString)"
            case let .importPreview(_, preview): "importPreview-\(preview.id.uuidString)"
            case .backups: "backups"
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
    @State private var activeSheet: ActiveSheet?
    @State private var exportDocument: SavedLibraryDocument?
    @State private var isExporting = false
    @State private var isImporting = false
    @State private var transferAlertMessage: String?
    @State private var confirmingStorageReset = false

    private var homePin: SavedPin? { library.pins.first { $0.role == .home } }
    private var workPin: SavedPin? { library.pins.first { $0.role == .work } }

    private var filteredPins: [SavedPin] {
        let base: [SavedPin]
        switch filter {
        case .all:
            base = library.pins
        case .favorites:
            base = library.pins.filter { $0.role == .favorite }
        case .shortcuts:
            base = library.pins.filter { $0.role == .home || $0.role == .work }
        case .history:
            base = []
        case let .collection(id):
            base = library.pins.filter { $0.collectionID == id }
        }
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let searched = trimmed.isEmpty ? base : base.filter { pin in
            pin.name.localizedCaseInsensitiveContains(trimmed) ||
                (pin.note?.localizedCaseInsensitiveContains(trimmed) == true)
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
            pin.resolvedCoordinate.map { (pin, $0) }
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                if library.healthState != .healthy {
                    recoveryBanner
                        .padding(.horizontal, NovaLayout.gutter)
                }
                headerControls
                if displayMode == .map && filter != .history {
                    mapPreview
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            if filter == .all && query.isEmpty {
                                shortcutsRow
                            }
                            if case let .collection(id) = filter, let collection = library.collection(for: id) {
                                collectionBanner(collection)
                            }
                            if filter == .history {
                                historySection
                            } else if filteredPins.isEmpty {
                                emptyState
                            } else {
                                LazyVStack(spacing: 10) {
                                    ForEach(filteredPins) { pin in
                                        SavedPinCard(
                                            pin: pin,
                                            collection: library.collection(for: pin.collectionID),
                                            onSelect: { onSelect(pin) },
                                            onNavigate: onNavigate.map { nav in { nav(pin) } },
                                            onEdit: { activeSheet = .editPin(pin) },
                                            onDelete: { library.remove(pin) }
                                        )
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, NovaLayout.gutter)
                        .padding(.bottom, 24)
                    }
                }
            }
            .background(NovaPalette.canvas.ignoresSafeArea())
            .navigationTitle("Library")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Section("Sort") {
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
                        }
                        Section("Collections") {
                            Button {
                                activeSheet = .newCollection
                            } label: {
                                Label("New collection", systemImage: "folder.badge.plus")
                            }
                        }
                        Section("Backup") {
                            Button {
                                do {
                                    exportDocument = SavedLibraryDocument(data: try library.exportArchiveData())
                                    isExporting = true
                                } catch {
                                    transferAlertMessage = String(localized: "Unable to export saved places.")
                                }
                            } label: {
                                Label("Export saved places", systemImage: "square.and.arrow.up")
                            }
                            Button {
                                isImporting = true
                            } label: {
                                Label("Import saved places", systemImage: "square.and.arrow.down")
                            }
                            if !library.backups.isEmpty {
                                Button {
                                    activeSheet = .backups
                                } label: {
                                    Label("Restore from backup", systemImage: "clock.arrow.circlepath")
                                }
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.subheadline.weight(.semibold))
                    }
                    .accessibilityLabel("Saved places options")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .sheet(item: $activeSheet) { item in
                switch item {
                case .newCollection:
                    CollectionEditorSheet(library: library, existing: nil)
                case let .editCollection(collection):
                    CollectionEditorSheet(library: library, existing: collection)
                case let .editPin(pin):
                    PinEditorSheet(library: library, pin: pin)
                case let .importPreview(rawData, preview):
                    ImportPreviewSheet(library: library, rawData: rawData, initialPreview: preview) { summary in
                        transferAlertMessage = summary
                    }
                case .backups:
                    BackupsSheet(library: library) { message in
                        transferAlertMessage = message
                    }
                }
            }
            .fileExporter(isPresented: $isExporting, document: exportDocument, contentType: .json,
                          defaultFilename: "NovaMaps-SavedPlaces") { result in
                if case .failure = result {
                    transferAlertMessage = String(localized: "Unable to export saved places.")
                }
            }
            .fileImporter(isPresented: $isImporting, allowedContentTypes: [.json]) { result in
                switch result {
                case let .success(url):
                    let accessed = url.startAccessingSecurityScopedResource()
                    defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                    do {
                        let data = try Data(contentsOf: url)
                        let preview = try library.previewImport(data, mode: .merge)
                        activeSheet = .importPreview(data, preview)
                    } catch let error as LibraryImportError {
                        transferAlertMessage = Self.localizedImportError(error)
                    } catch {
                        transferAlertMessage = String(localized: "Unable to import saved places.")
                    }
                case .failure:
                    transferAlertMessage = String(localized: "Unable to import saved places.")
                }
            }
            .alert("Saved places", isPresented: Binding(get: { transferAlertMessage != nil },
                                                        set: { if !$0 { transferAlertMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                if let msg = transferAlertMessage { Text(msg) }
            }
            .alert("Reset corrupted storage?", isPresented: $confirmingStorageReset) {
                Button("Cancel", role: .cancel) {}
                Button("Reset", role: .destructive) {
                    library.acknowledgeAndResetCorruptedStorage()
                }
            } message: {
                Text("A backup copy of your original raw data remains safely preserved. Active saved places will start fresh.")
            }
        }
        .presentationDetents([.medium, .large])
        .tint(NovaPalette.accent)
    }

    private var recoveryBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: library.healthState.isWriteProtected ? "exclamationmark.shield.fill" : "checkmark.shield.fill")
                    .foregroundStyle(library.healthState.isWriteProtected ? NovaPalette.critical : NovaPalette.warning)
                VStack(alignment: .leading, spacing: 2) {
                    Text(recoveryBannerTitle)
                        .font(.subheadline.weight(.bold))
                    Text(recoveryBannerMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 8) {
                if !library.backups.isEmpty {
                    Button("Restore from backup") {
                        activeSheet = .backups
                    }
                    .font(.caption.weight(.bold))
                    .buttonStyle(.borderedProminent)
                }
                if case .writeProtectedCorrupted = library.healthState {
                    Button("Reset storage", role: .destructive) {
                        confirmingStorageReset = true
                    }
                    .font(.caption.weight(.semibold))
                    .buttonStyle(.bordered)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .novaGlassCard(radius: 16)
    }

    private var recoveryBannerTitle: LocalizedStringKey {
        switch library.healthState {
        case .healthy: ""
        case .recoveredPartial: "Partial recovery completed"
        case .writeProtectedCorrupted: "Saved data protected"
        case .writeProtectedFutureSchema: "Newer data format detected"
        }
    }

    private var recoveryBannerMessage: LocalizedStringKey {
        switch library.healthState {
        case .healthy:
            ""
        case let .recoveredPartial(_, dropped, _):
            "Recovered valid places and kept a backup of the original data (\(dropped) unreadable)."
        case .writeProtectedCorrupted:
            "Original data could not be read and is write-protected to prevent data loss."
        case .writeProtectedFutureSchema:
            "Your saved places were created by a newer version of Nova Maps and are write-protected."
        }
    }

    private static func localizedImportError(_ error: LibraryImportError) -> String {
        switch error {
        case .archiveTooLarge:
            return String(localized: "The archive exceeds the 5 MB safety limit.")
        case .unsupportedSchemaVersion:
            return String(localized: "This archive uses an unsupported schema version.")
        case .tooManyItems:
            return String(localized: "The archive exceeds the maximum item limit.")
        case .invalidCoordinates:
            return String(localized: "The archive contains invalid geographic coordinates.")
        case .writeProtectedLibrary:
            return String(localized: "Saved places are write-protected until restored or reset.")
        case .invalidJSON, .noValidItems, .corruptedItemsRequireConfirmation, .encodingFailed:
            return String(localized: "Unable to import saved places.")
        }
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
                    filterPill(title: "All", isSelected: filter == .all) { filter = .all }
                    filterPill(title: "Favorites", isSelected: filter == .favorites) { filter = .favorites }
                    filterPill(title: "Home & Work", isSelected: filter == .shortcuts) { filter = .shortcuts }
                    ForEach(library.collections) { collection in
                        let selected = filter == .collection(collection.id)
                        let tint = Color(uiColor: RouteOverlayManager.color(fromHex: collection.colorHex) ?? .systemBlue)
                        Button {
                            withAnimation(.snappy(duration: 0.2)) { filter = .collection(collection.id) }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: collection.icon)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(selected ? Color.white : tint)
                                Text(collection.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(selected ? Color.white : Color.primary)
                            }
                            .padding(.horizontal, 13)
                            .frame(height: 34)
                            .background(selected ? tint : NovaPalette.card, in: Capsule())
                            .overlay(Capsule().strokeBorder(selected ? Color.clear : NovaPalette.cardBorder, lineWidth: 0.75))
                        }
                        .buttonStyle(.plain)
                    }
                    filterPill(title: "Recent searches", isSelected: filter == .history) { filter = .history }

                    Button {
                        activeSheet = .newCollection
                    } label: {
                        Label("New collection", systemImage: "plus")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(NovaPalette.accent)
                            .padding(.horizontal, 12)
                            .frame(height: 34)
                            .background(NovaPalette.accent.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, NovaLayout.gutter)
            }
        }
    }

    private func filterPill(title: LocalizedStringKey, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) { action() }
        } label: {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isSelected ? Color.white : Color.primary)
                .padding(.horizontal, 14)
                .frame(height: 34)
                .background(isSelected ? NovaPalette.accent : NovaPalette.card, in: Capsule())
                .overlay(Capsule().strokeBorder(isSelected ? Color.clear : NovaPalette.cardBorder, lineWidth: 0.75))
        }
        .buttonStyle(.plain)
    }

    private func collectionBanner(_ collection: SavedCollection) -> some View {
        let tint = Color(uiColor: RouteOverlayManager.color(fromHex: collection.colorHex) ?? .systemBlue)
        return HStack(spacing: 10) {
            Image(systemName: collection.icon)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(tint.gradient, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(collection.name)
                    .font(.subheadline.weight(.bold))
                Text(LocalizedStringKey(collection.isVisibleOnMap ? "Visible on map" : "Hidden on map"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                library.toggleCollectionOnMap(collection.id)
            } label: {
                Image(systemName: collection.isVisibleOnMap ? "eye.fill" : "eye.slash")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(collection.isVisibleOnMap ? tint : .secondary)
                    .frame(width: 34, height: 34)
                    .background(NovaPalette.inset, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Show on map")

            Button {
                activeSheet = .editCollection(collection)
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 34, height: 34)
                    .background(NovaPalette.inset, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Edit collection")
        }
        .padding(12)
        .novaGlassCard(radius: 18)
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

    private var emptyState: some View {
        ContentUnavailableView(
            "No saved places",
            systemImage: "bookmark",
            description: Text("Select any place on the map to save it for quick access.")
        )
        .padding(.top, 24)
    }

    private var mapPreview: some View {
        ZStack {
            if coordinatePins.isEmpty {
                ContentUnavailableView("No mappable places", systemImage: "map")
            } else {
                Map {
                    ForEach(coordinatePins, id: \.0.id) { pin, point in
                        let col = library.collection(for: pin.collectionID)
                        let tint = col.flatMap { RouteOverlayManager.color(fromHex: $0.colorHex) }.map(Color.init(uiColor:)) ?? pinRoleTint(pin.role)
                        Annotation(pin.name.isEmpty ? pin.role.rawValue.capitalized : pin.name, coordinate: point.coordinate) {
                            Button {
                                onSelect(pin)
                            } label: {
                                Image(systemName: col?.icon ?? pin.role.symbol)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 30, height: 30)
                                    .background(tint.gradient, in: Circle())
                                    .shadow(color: .black.opacity(0.22), radius: 4, y: 2)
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

    private func pinRoleTint(_ role: SavedPinRole) -> Color {
        switch role {
        case .home: NovaPalette.accent
        case .work: .purple
        case .favorite: .orange
        }
    }
}

@MainActor
private struct SavedPinCard: View {
    let pin: SavedPin
    let collection: SavedCollection?
    let onSelect: () -> Void
    let onNavigate: (() -> Void)?
    let onEdit: () -> Void
    let onDelete: () -> Void

    private var tint: Color {
        if let collection, let color = RouteOverlayManager.color(fromHex: collection.colorHex) {
            return Color(uiColor: color)
        }
        switch pin.role {
        case .home: return NovaPalette.accent
        case .work: return .purple
        case .favorite: return .orange
        }
    }

    private var iconName: String {
        collection?.icon ?? pin.role.symbol
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: iconName)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(tint.gradient, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(pin.name.isEmpty ? pin.role.title : LocalizedStringKey(pin.name))
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                if let collection {
                    Text(collection.name)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(tint)
                } else {
                    Text(pin.role.title)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let note = pin.note, !note.isEmpty {
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 4)

            if let onNavigate {
                Button(action: onNavigate) {
                    Image(systemName: "arrow.triangle.turn.up.right.diamond.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(NovaPalette.startGradient, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Directions")
            }

            Menu {
                if let point = pin.resolvedCoordinate, let wazeURL = WazeHandoff.navigationURL(for: point) {
                    Link(destination: wazeURL) {
                        Label("Open in Waze", systemImage: "car.fill")
                    }
                }
                Button {
                    onEdit()
                } label: {
                    Label("Edit", systemImage: "pencil")
                }
                Button(role: .destructive, action: onDelete) {
                    Label("Delete", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 32, height: 32)
            }
            .accessibilityLabel("More")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .novaGlassCard(radius: 18)
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
    }
}

@MainActor
private struct CollectionEditorSheet: View {
    let library: LocalLibrary
    let existing: SavedCollection?

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var icon = "bookmark.fill"
    @State private var colorHex = "0A84FF"
    @State private var isVisibleOnMap = true

    var body: some View {
        NavigationStack {
            Form {
                Section("Collection") {
                    TextField("Collection name", text: $name)
                    Toggle("Show on map", isOn: $isVisibleOnMap)
                }

                Section("Color") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) {
                        ForEach(SavedCollection.defaultColorHexes, id: \.self) { hex in
                            let color = Color(uiColor: RouteOverlayManager.color(fromHex: hex) ?? .systemBlue)
                            Button {
                                colorHex = hex
                            } label: {
                                Circle()
                                    .fill(color.gradient)
                                    .frame(width: 34, height: 34)
                                    .overlay(
                                        Circle().strokeBorder(colorHex == hex ? Color.primary : Color.clear, lineWidth: 2.5)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Icon") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 12) {
                        ForEach(SavedCollection.defaultIcons, id: \.self) { symbol in
                            let selected = icon == symbol
                            let tint = Color(uiColor: RouteOverlayManager.color(fromHex: colorHex) ?? .systemBlue)
                            Button {
                                icon = symbol
                            } label: {
                                Image(systemName: symbol)
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(selected ? .white : .primary)
                                    .frame(width: 38, height: 38)
                                    .background(selected ? tint : NovaPalette.inset, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                if let existing {
                    Section {
                        Button("Delete collection", role: .destructive) {
                            library.deleteCollection(existing)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(LocalizedStringKey(existing == nil ? "New collection" : "Edit collection"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if var updated = existing {
                            updated.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
                            updated.icon = icon
                            updated.colorHex = colorHex
                            updated.isVisibleOnMap = isVisibleOnMap
                            library.updateCollection(updated)
                        } else {
                            library.createCollection(name: name, icon: icon, colorHex: colorHex, isVisibleOnMap: isVisibleOnMap)
                        }
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                if let existing {
                    name = existing.name
                    icon = existing.icon
                    colorHex = existing.colorHex
                    isVisibleOnMap = existing.isVisibleOnMap
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

@MainActor
private struct PinEditorSheet: View {
    let library: LocalLibrary
    let pin: SavedPin

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var note = ""
    @State private var role: SavedPinRole = .favorite
    @State private var collectionID: UUID?

    var body: some View {
        NavigationStack {
            Form {
                Section("Place") {
                    TextField("Name (optional)", text: $name)
                    TextField("Note (optional)", text: $note, axis: .vertical)
                        .lineLimit(2...5)
                }
                Section("Category") {
                    Picker("Role", selection: $role) {
                        ForEach(SavedPinRole.allCases, id: \.self) { item in
                            Label(item.title, systemImage: item.symbol).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    if role == .favorite && !library.collections.isEmpty {
                        Picker("Collection", selection: $collectionID) {
                            Text("None").tag(UUID?.none)
                            ForEach(library.collections) { col in
                                Label(col.name, systemImage: col.icon).tag(UUID?.some(col.id))
                            }
                        }
                    }
                }
            }
            .navigationTitle("Edit place")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        library.updatePin(pin, name: name, note: note, role: role, collectionID: collectionID)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                name = pin.name
                note = pin.note ?? ""
                role = pin.role
                collectionID = pin.collectionID
            }
        }
        .presentationDetents([.medium])
    }
}

struct SavedLibraryDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.json]
    let data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

@MainActor
private struct ImportPreviewSheet: View {
    let library: LocalLibrary
    let rawData: Data
    let initialPreview: LibraryImportPreview
    let onCompleted: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var mode: LibraryImportMode = .merge
    @State private var preview: LibraryImportPreview
    @State private var allowCorruptedPartial = false
    @State private var confirmingReplace = false

    init(library: LocalLibrary, rawData: Data, initialPreview: LibraryImportPreview, onCompleted: @escaping (String) -> Void) {
        self.library = library
        self.rawData = rawData
        self.initialPreview = initialPreview
        self.onCompleted = onCompleted
        _preview = State(initialValue: initialPreview)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Import mode") {
                    Picker("Mode", selection: $mode) {
                        Text("Merge").tag(LibraryImportMode.merge)
                        Text("Replace all").tag(LibraryImportMode.replace)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: mode) { _, newMode in
                        if let updated = try? library.previewImport(rawData, mode: newMode) {
                            preview = updated
                        }
                    }
                    Text("An automatic backup of your current library is created before importing.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Preview") {
                    LabeledContent("New places", value: "\(preview.newPinCount)")
                    LabeledContent("New collections", value: "\(preview.newCollectionCount)")
                    LabeledContent("Duplicates skipped", value: "\(preview.duplicatePinCount + preview.duplicateCollectionCount)")
                    if preview.invalidItemCount > 0 {
                        LabeledContent("Invalid items", value: "\(preview.invalidItemCount)")
                            .foregroundStyle(NovaPalette.critical)
                    }
                }

                if preview.invalidItemCount > 0 {
                    Section("Corrupted items") {
                        Toggle("Import valid items only", isOn: $allowCorruptedPartial)
                        Text("Some entries in this archive are invalid and will be skipped.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Import preview")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Import") {
                        if mode == .replace {
                            confirmingReplace = true
                        } else {
                            performCommit()
                        }
                    }
                    .fontWeight(.semibold)
                    .disabled(preview.invalidItemCount > 0 && !allowCorruptedPartial)
                }
            }
            .alert("Replace all saved places?", isPresented: $confirmingReplace) {
                Button("Cancel", role: .cancel) {}
                Button("Replace all", role: .destructive) {
                    performCommit()
                }
            } message: {
                Text("Existing saved places will be replaced. An automatic backup is created first so you can restore anytime.")
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func performCommit() {
        do {
            let summary = try library.commitImport(preview, mode: mode, allowPartialCorruptedItems: allowCorruptedPartial)
            onCompleted(String(localized: "Imported \(summary.pinsAdded) places and \(summary.collectionsAdded) collections."))
        } catch {
            onCompleted(String(localized: "Unable to import saved places."))
        }
        dismiss()
    }
}

@MainActor
private struct BackupsSheet: View {
    let library: LocalLibrary
    let onResult: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if library.backups.isEmpty {
                    ContentUnavailableView("No backups available", systemImage: "clock.arrow.circlepath")
                } else {
                    ForEach(library.backups) { backup in
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(backup.createdAt.formatted(date: .abbreviated, time: .shortened))
                                    .font(.subheadline.weight(.semibold))
                                Text("\(backup.itemCount) places · \(backup.reason.rawValue)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("Restore") {
                                do {
                                    try library.restoreBackup(id: backup.id)
                                    onResult(String(localized: "Backup restored."))
                                } catch {
                                    onResult(String(localized: "Unable to restore backup."))
                                }
                                dismiss()
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                        }
                    }
                }
            }
            .navigationTitle("Restore from backup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
