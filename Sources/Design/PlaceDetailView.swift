import MapKit
import OSLog
import SwiftUI
import UIKit

@MainActor
struct PlaceDetailView: View {
    private enum Sheet: Identifiable {
        case more
        case lookAround
        case save
        case photo(PlacePhoto)

        var id: String {
            switch self {
            case .more: "more"
            case .lookAround: "lookAround"
            case .save: "save"
            case let .photo(photo): "photo-\(photo.id)"
            }
        }
    }

    private enum Imagery {
        case loading, available(MKLookAroundScene), noCoverage, failed
    }

    private enum DetailTab: String, CaseIterable, Identifiable {
        case overview, photos, more
        var id: String { rawValue }

        var title: LocalizedStringKey {
            switch self {
            case .overview: "Overview"
            case .photos: "Photos"
            case .more: "More"
            }
        }
    }

    let selection: MapSelection
    let map: MapEngine
    let library: LocalLibrary
    let units: DistanceUnits
    var settings: MapSettings? = nil
    var isOffline: Bool = false
    var batchIndex: Int? = nil
    var batchCount: Int = 0
    var onStepResult: ((Int) -> Void)? = nil
    let onRoute: () -> Void
    let onMeasure: () -> Void
    var onClose: (() -> Void)? = nil

    @Environment(\.locale) private var locale
    @Environment(\.colorScheme) private var scheme
    @State private var sheet: Sheet?
    @State private var imagery: Imagery = .loading
    @State private var enrichment = PlaceEnrichmentService()
    @State private var fuelPrices = FuelPriceStore()
    @State private var hoursExpanded = false
    @State private var copiedCoordinates = false
    @State private var activeTab: DetailTab = .overview

    private var category: PlaceCategory? {
        selection.item.flatMap { item in
            PlaceCategory.allCases.first { category in
                category.mapKitCategories.contains { $0 == item.pointOfInterestCategory }
            }
        }
    }

    private var effectivePhone: String? {
        if let applePhone = selection.item?.phoneNumber, !applePhone.isEmpty { return applePhone }
        return enrichment.details?.phone
    }

    private var effectiveWebsite: URL? {
        if let appleURL = selection.item?.url,
           ["http", "https"].contains(appleURL.scheme?.lowercased() ?? "") {
            return appleURL
        }
        return enrichment.details?.website
    }

    private var hasPhotosSection: Bool {
        if let photos = enrichment.details?.photos, !photos.isEmpty { return true }
        if case .available = imagery { return true }
        return false
    }

    private var availableTabs: [DetailTab] {
        var tabs: [DetailTab] = [.overview]
        if hasPhotosSection { tabs.append(.photos) }
        tabs.append(.more)
        return tabs
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let idx = batchIndex, batchCount > 1, let onStepResult {
                resultPagerBar(index: idx, total: batchCount, onStep: onStepResult)
            }
            heading
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 24).onEnded { value in
                        guard let onStepResult, batchCount > 1,
                              abs(value.translation.width) > abs(value.translation.height) * 1.35 else { return }
                        if value.translation.width < -28 {
                            onStepResult(1)
                        } else if value.translation.width > 28 {
                            onStepResult(-1)
                        }
                    }
                )

            if activeTab == .overview {
                if let photos = enrichment.details?.photos, !photos.isEmpty {
                    photoGallery(photos)
                }
                addressAndShareRow
                if let hours = enrichment.details?.openingHours {
                    openingHoursCard(hours)
                }
                actionBar
                if let description = enrichment.details?.description, !description.isEmpty {
                    descriptionCard(description, source: enrichment.details?.descriptionSource)
                }
                if let amenities = enrichment.details?.amenities, !amenities.isEmpty {
                    amenitiesStrip(amenities)
                }
                FuelPriceSection(store: fuelPrices)
                imageryContent
                informationCard
                attributionFooter
            } else if activeTab == .photos {
                if let photos = enrichment.details?.photos, !photos.isEmpty {
                    photoGallery(photos)
                }
                imageryContent
                attributionFooter
            } else {
                moreActionsSection
                externalMapsCard
                attributionFooter
            }

            detailSectionTabs
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sheet(item: $sheet) { requested in
            switch requested {
            case .more:
                if let item = selection.item { NativePlaceCard(item: item) }
            case .lookAround:
                if case let .available(scene) = imagery { LookAroundViewer(scene: scene) }
            case .save:
                SavePlaceSheet(selection: selection, library: library)
            case let .photo(photo):
                PlacePhotoLightboxView(photo: photo)
            }
        }
        .task(id: selection.id) {
            hoursExpanded = false
            activeTab = .overview
            async let lookAroundTask: Void = loadImagery()
            if let settings {
                enrichment.enrich(selection: selection, settings: settings, isOffline: isOffline)
            }
            loadFuelPrices()
            await lookAroundTask
        }
        .onChange(of: enrichment.details?.openingHours) { _, hours in
            VerifiedPlaceHoursStore.store(hours, for: selection)
        }
    }

    /// Loads the confirmed fuel prices for a fuel station.
    ///
    /// The lookup only runs for a place the source can cover. It never changes the selection,
    /// the result order or the map viewport.
    private func loadFuelPrices() {
        guard category == .fuel, !isOffline else {
            fuelPrices.cancel()
            return
        }
        let countryCode = GlobalRegionEngine.countryCode(at: selection.point)
        let address = selection.item?.placemark.title
        let name = selection.title
        fuelPrices.load(for: selection.point, address: address, name: name, countryCode: countryCode)
    }

    private func resultPagerBar(index: Int, total: Int, onStep: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 10) {
            Button {
                NovaHaptics.selection()
                onStep(-1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(index > 0 ? Color.primary : Color.secondary.opacity(0.4))
                    .frame(width: 30, height: 30)
                    .background(NovaPalette.inset, in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(index <= 0)
            .accessibilityLabel("Previous result")

            Spacer()

            Text("\(index + 1) / \(total)")
                .font(.caption.weight(.bold).monospacedDigit())
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("placeDetailPagerCount")

            Spacer()

            Button {
                NovaHaptics.selection()
                onStep(1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(index + 1 < total ? Color.primary : Color.secondary.opacity(0.4))
                    .frame(width: 30, height: 30)
                    .background(NovaPalette.inset, in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(index + 1 >= total)
            .accessibilityLabel("Next result")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .novaGlassCard(radius: 14)
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(selection.title)
                        .font(.system(size: 23, weight: .bold))
                        .foregroundStyle(NovaPalette.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("placeTitle")

                    HStack(spacing: 6) {
                        if let category {
                            Text(category.title)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(NovaPalette.textSecondary)
                        }
                        if let origin = map.routingLocation() {
                            if category != nil {
                                Text("·").foregroundStyle(NovaPalette.textSecondary)
                            }
                            Text(units.format(meters: origin.distance(to: selection.point), locale: locale))
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                                .foregroundStyle(NovaPalette.textSecondary)
                        }
                    }
                    .lineLimit(1)
                }
                Spacer(minLength: 8)
                if let onClose {
                    Button(action: onClose) {
                        Image(systemName: "xmark")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(NovaPalette.textPrimary)
                            .frame(width: 36, height: 36)
                            .background(NovaPalette.cardElevated, in: Circle())
                            .overlay(Circle().strokeBorder(NovaPalette.cardBorder, lineWidth: 1))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(NovaPressButtonStyle())
                    .accessibilityLabel("Close place")
                    .accessibilityIdentifier("closePlaceDetail")
                }
            }
        }
    }

    @ViewBuilder
    private var addressAndShareRow: some View {
        let shortAddress = selection.item.flatMap { PlaceResult.shortAddress(of: $0) }
        let fullAddress = selection.item?.placemark.title
        let displayAddress = (shortAddress?.isEmpty == false ? shortAddress : nil) ?? fullAddress ?? selection.point.displayText(locale: locale)

        HStack(spacing: 12) {
            Image(systemName: "mappin.circle.fill")
                .font(.title3)
                .foregroundStyle(NovaPalette.accent)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(displayAddress)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(NovaPalette.textPrimary)
                    .lineLimit(2)
                if let shortAddress, let fullAddress, fullAddress != shortAddress, !fullAddress.isEmpty {
                    Text(fullAddress)
                        .font(.caption)
                        .foregroundStyle(NovaPalette.textSecondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let shareURL {
                ShareLink(item: shareURL) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(NovaPalette.textPrimary)
                        .frame(width: 40, height: 40)
                        .background(NovaPalette.cardElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(NovaPalette.cardBorder, lineWidth: 1))
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Share place")
            }
        }
        .padding(.vertical, 4)
    }

    private var moreActionsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let existing = library.existingPin(for: selection.reference) {
                Button {
                    library.togglePinnedDestination(existing.id)
                    NovaHaptics.selection()
                } label: {
                    infoRow(
                        icon: library.isPinnedDestination(existing.id) ? "pin.slash" : "pin",
                        tint: NovaPalette.accent,
                        text: Text(library.isPinnedDestination(existing.id) ? "Unpin from Search" : "Pin in Search"),
                        showsChevron: true
                    )
                }
                .buttonStyle(.plain)
                .novaGlassCard(radius: 16)
            }

            if let phone = effectivePhone, let dial = dialURL(phone) {
                Link(destination: dial) {
                    infoRow(icon: "phone.fill", tint: .green, text: Text(phone), showsChevron: true)
                }
                .novaGlassCard(radius: 16)
            }

            if let wazeURL = WazeHandoff.navigationURL(for: selection.point) {
                Link(destination: wazeURL) {
                    infoRow(icon: "car.fill", tint: NovaPalette.accent, text: Text("Open in Waze"), showsChevron: true)
                }
                .novaGlassCard(radius: 16)
                .accessibilityIdentifier("placeDetailOpenInWaze")
            }

            Button(action: onMeasure) {
                infoRow(icon: "ruler", tint: NovaPalette.accent, text: Text("Measure distance"), showsChevron: true)
            }
            .buttonStyle(.plain)
            .novaGlassCard(radius: 16)
            .accessibilityIdentifier("startMeasurementMore")
        }
    }

    private var detailSectionTabs: some View {
        HStack(spacing: 4) {
            ForEach(availableTabs) { tab in
                let isSelected = activeTab == tab
                Button {
                    NovaHaptics.selection()
                    withAnimation(.snappy(duration: 0.2)) {
                        activeTab = tab
                    }
                } label: {
                    Text(tab.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isSelected ? Color.white : NovaPalette.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background {
                            if isSelected {
                                Capsule().fill(NovaPalette.primaryFillGradient(for: scheme))
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(NovaPalette.card, in: Capsule())
        .overlay(Capsule().strokeBorder(NovaPalette.cardBorder, lineWidth: 1))
    }

    @ViewBuilder
    private func openingStatusBadge(_ state: OpeningState) -> some View {
        switch state {
        case .open24Hours:
            Text("Open 24 hours")
                .font(.caption.weight(.bold))
                .foregroundStyle(NovaPalette.positive)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(NovaPalette.positive.opacity(0.14), in: Capsule())
        case let .open(closesAt):
            HStack(spacing: 4) {
                Text("Open")
                    .font(.caption.weight(.bold))
                if let closesAt {
                    Text("· \(closesAt)")
                        .font(.caption.weight(.semibold).monospacedDigit())
                }
            }
            .foregroundStyle(NovaPalette.positive)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(NovaPalette.positive.opacity(0.14), in: Capsule())
        case let .closed(opensAt):
            HStack(spacing: 4) {
                Text("Closed")
                    .font(.caption.weight(.bold))
                if let opensAt {
                    Text("· \(opensAt)")
                        .font(.caption.weight(.semibold).monospacedDigit())
                }
            }
            .foregroundStyle(NovaPalette.critical)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(NovaPalette.critical.opacity(0.14), in: Capsule())
        case .unknown:
            EmptyView()
        }
    }

    private var actionBar: some View {
        HStack(spacing: 10) {
            Button(action: {
                NovaHaptics.impact(.light)
                onRoute()
            }) {
                HStack(spacing: 8) {
                    Image(systemName: "location.fill")
                        .font(.subheadline.weight(.bold))
                        .accessibilityHidden(true)
                    Text("Directions")
                        .font(.headline.weight(.bold))
                }
            }
            .buttonStyle(NovaMintActionStyle())
            .accessibilityIdentifier("directionsForPlace")

            if selection.reference != nil {
                let isSaved = library.existingPin(for: selection.reference) != nil
                Button {
                    NovaHaptics.selection()
                    sheet = .save
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: isSaved ? "bookmark.fill" : "bookmark")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(isSaved ? NovaPalette.favoritePink : NovaPalette.textPrimary)
                        Text(isSaved ? "Saved" : "Save")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(NovaPalette.textPrimary)
                    }
                    .padding(.horizontal, 18)
                    .frame(minWidth: 112, minHeight: 54)
                    .background(NovaPalette.cardElevated, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(
                                scheme == .dark ? NovaPalette.accentViolet.opacity(0.45) : NovaPalette.cardBorder,
                                lineWidth: 1
                            )
                    )
                }
                .buttonStyle(NovaPressButtonStyle())
                .accessibilityLabel(isSaved ? "Saved" : "Save place")
                .accessibilityIdentifier("savePlaceButton")
            }
        }
    }

    private func secondaryActionTile(title: LocalizedStringKey, icon: String, tint: Color) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(tint)
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: 50)
        .novaGlassCard(radius: 12)
    }

    private func photoGallery(_ photos: [PlacePhoto]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(photos) { photo in
                    Button {
                        sheet = .photo(photo)
                    } label: {
                        ZStack(alignment: .bottomLeading) {
                            AsyncImage(url: photo.thumbnailURL) { phase in
                                switch phase {
                                case .empty:
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .fill(NovaPalette.inset)
                                        .overlay(ProgressView())
                                case let .success(image):
                                    image
                                        .resizable()
                                        .scaledToFill()
                                case .failure:
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .fill(NovaPalette.inset)
                                        .overlay(Image(systemName: "photo").foregroundStyle(.secondary))
                                @unknown default:
                                    EmptyView()
                                }
                            }
                            .frame(width: 220, height: 138)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                            Text("\(photo.author) · \(photo.license)")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(.black.opacity(0.62), in: Capsule())
                                .padding(8)
                        }
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(NovaPalette.cardBorder, lineWidth: 0.75)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func openingHoursCard(_ hours: ParsedOpeningHours) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.snappy(duration: 0.22)) {
                    hoursExpanded.toggle()
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "clock.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 28, height: 28)
                        .background(NovaPalette.positive.gradient, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Opening hours")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                        if hours.schedule.isEmpty {
                            Text(hours.raw)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    if !hours.schedule.isEmpty {
                        Image(systemName: hoursExpanded ? "chevron.up" : "chevron.down")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.secondary)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if hours.hasSpecialRules {
                Label("Public-holiday or seasonal hours may differ. Open-now status is not asserted.",
                      systemImage: "exclamationmark.circle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if hoursExpanded && !hours.schedule.isEmpty {
                Divider()
                VStack(spacing: 6) {
                    ForEach(hours.schedule) { day in
                        HStack {
                            Text(weekdayTitle(day.weekdayIndex))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Spacer()
                            if day.isClosed {
                                Text("Closed")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.tertiary)
                            } else {
                                Text(day.rangesText)
                                    .font(.caption.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(.primary)
                            }
                        }
                    }
                }
            }
        }
        .padding(14)
        .novaGlassCard(radius: 18)
    }

    private func descriptionCard(_ text: String, source: String?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(text)
                .font(.subheadline)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
            if let source {
                Text(source)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .novaGlassCard(radius: 18)
    }

    private func amenitiesStrip(_ amenities: [PlaceAmenity]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(amenities) { amenity in
                    HStack(spacing: 6) {
                        Image(systemName: amenity.icon)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(NovaPalette.accent)
                        Text(LocalizedStringKey(amenity.labelKey))
                            .font(.caption.weight(.semibold))
                        if let value = amenity.valueText {
                            Text(value)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .novaGlassCard(radius: 12)
                }
            }
        }
    }

    @ViewBuilder
    private var imageryContent: some View {
        switch imagery {
        case .loading:
            HStack(spacing: 8) {
                ProgressView()
                Text("Loading Look Around")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .novaGlassCard(radius: 14)
        case let .available(scene):
            ZStack(alignment: .bottomTrailing) {
                LookAroundPreview(initialScene: scene, allowsNavigation: false)
                    .frame(height: 156)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(NovaPalette.cardBorder, lineWidth: 1)
                    )

                Button {
                    sheet = .lookAround
                } label: {
                    Label("Look Around", systemImage: "binoculars.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 12)
                        .frame(height: 34)
                        .novaGlassPill()
                }
                .buttonStyle(.plain)
                .padding(10)
            }
        case .noCoverage:
            Label("No Look Around coverage here", systemImage: "binoculars")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .failed:
            Label("Look Around is unavailable", systemImage: "binoculars")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var informationCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Place information")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.horizontal, 14)
                .padding(.top, 12)
                .padding(.bottom, 6)

            if let item = selection.item, let address = item.placemark.title, address != PlaceResult.shortAddress(of: item) {
                infoRow(icon: "mappin.and.ellipse", tint: .red, text: Text(address))
                Divider().padding(.leading, 48)
            }

            if let phone = effectivePhone, !phone.isEmpty {
                if let dial = dialURL(phone) {
                    Link(destination: dial) {
                        infoRow(icon: "phone.fill", tint: .green, text: Text(phone), showsChevron: true)
                    }
                } else {
                    infoRow(icon: "phone.fill", tint: .green, text: Text(phone))
                }
                Divider().padding(.leading, 48)
            }

            if let url = effectiveWebsite {
                Link(destination: url) {
                    infoRow(icon: "safari.fill", tint: .blue, text: Text("Website"), showsChevron: true)
                }
                Divider().padding(.leading, 48)
            }

            if selection.item != nil {
                Button { sheet = .more } label: {
                    infoRow(icon: "info.circle.fill", tint: .indigo, text: Text("More place information"), showsChevron: true)
                }
                .buttonStyle(.plain)
                Divider().padding(.leading, 48)
            }

            Button {
                UIPasteboard.general.string = selection.point.copyText
                NovaHaptics.success()
                withAnimation(.snappy(duration: 0.2)) { copiedCoordinates = true }
                Task {
                    try? await Task.sleep(for: .seconds(1.8))
                    withAnimation(.snappy(duration: 0.2)) { copiedCoordinates = false }
                }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: copiedCoordinates ? "checkmark" : "document.on.document")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 28, height: 28)
                        .background((copiedCoordinates ? NovaPalette.positive : Color.secondary).gradient,
                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    Text(selection.point.displayText(locale: locale))
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.primary)
                    Spacer(minLength: 4)
                    if copiedCoordinates {
                        Text("Copied")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(NovaPalette.positive)
                    }
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 46)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Copy coordinates")
            .accessibilityValue(Text(selection.point.displayText(locale: locale)))

            Divider().padding(.leading, 48)

            Button(action: onMeasure) {
                infoRow(icon: "ruler", tint: NovaPalette.accent, text: Text("Measure distance"), showsChevron: true)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("startMeasurement")
        }
        .padding(.bottom, 4)
        .novaGlassCard(radius: 20)
    }

    private var externalMapsCard: some View {
        HStack(spacing: 10) {
            if let appleURL = appleMapsURL {
                Link(destination: appleURL) {
                    HStack(spacing: 6) {
                        Image(systemName: "map.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(NovaPalette.accent)
                        Text("Open in Apple Maps")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, minHeight: 42)
                    .padding(.horizontal, 10)
                    .novaGlassCard(radius: 14)
                }
            }
        }
    }

    private var attributionFooter: some View {
        var sources: [String] = [selection.provider.displayName]
        if let enriched = enrichment.details {
            for attr in enriched.attributions {
                let label = attr.detail ?? attr.provider.displayName
                if !sources.contains(label) { sources.append(label) }
            }
        }
        return Text(sources.joined(separator: " · "))
            .font(.caption2)
            .foregroundStyle(.tertiary)
            .padding(.horizontal, 4)
    }

    private func infoRow(icon: String, tint: Color, text: Text, showsChevron: Bool = false) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(tint.gradient, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .accessibilityHidden(true)
            text
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 4)
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 46)
        .contentShape(Rectangle())
    }

    private func weekdayTitle(_ index: Int) -> String {
        let symbols = Calendar.current.shortWeekdaySymbols // Sunday = 0 ... Saturday = 6
        let gregIndex = (index + 1) % 7
        guard symbols.indices.contains(gregIndex) else { return "" }
        return symbols[gregIndex].capitalized
    }

    private var shareURL: URL? { appleMapsURL }

    private var appleMapsURL: URL? {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "maps.apple.com"
        components.path = "/"
        components.queryItems = [
            URLQueryItem(name: "ll", value: selection.point.copyText),
            URLQueryItem(name: "q", value: selection.title)
        ]
        return components.url
    }

    /// Official Waze public HTTPS deep link for an explicit user tap with valid destination coordinates.
    static func wazeURL(for point: GeoPoint) -> URL? {
        WazeHandoff.navigationURL(for: point)
    }

    private func dialURL(_ phone: String) -> URL? {
        let digits = phone.filter { $0 == "+" || ($0.isASCII && $0.isNumber) }
        guard digits.contains(where: \.isNumber) else { return nil }
        return URL(string: "tel:\(digits)")
    }

    private func loadImagery() async {
        let request = MKLookAroundSceneRequest(coordinate: selection.point.coordinate)
        do {
            let scene = try await withTaskCancellationHandler {
                try await request.scene
            } onCancel: {
                Task { @MainActor in request.cancel() }
            }
            guard !Task.isCancelled else { return }
            imagery = scene.map(Imagery.available) ?? .noCoverage
        } catch {
            guard !Task.isCancelled else { return }
            imagery = .failed
            Diagnostics.map.debug("Look Around failed, error code \((error as NSError).code, privacy: .public)")
        }
    }
}

@MainActor
private struct SavePlaceSheet: View {
    let selection: MapSelection
    let library: LocalLibrary

    @Environment(\.dismiss) private var dismiss
    @State private var name: String = ""
    @State private var note: String = ""
    @State private var role: SavedPinRole = .favorite
    @State private var collectionID: UUID? = nil

    var body: some View {
        NavigationStack {
            Form {
                Section("Place") {
                    TextField("Name (optional)", text: $name)
                    TextField("Note (optional)", text: $note, axis: .vertical)
                        .lineLimit(2...4)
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
                            ForEach(library.collections) { collection in
                                Label(collection.name, systemImage: collection.icon).tag(UUID?.some(collection.id))
                            }
                        }
                    }
                }
            }
            .navigationTitle("Save place")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if let reference = selection.reference {
                            library.save(
                                reference: reference,
                                name: name,
                                role: role,
                                coordinate: selection.point,
                                note: note,
                                collectionID: collectionID,
                                provider: selection.provider
                            )
                            NovaHaptics.success()
                        }
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                name = selection.title
            }
        }
        .presentationDetents([.medium])
        .presentationBackground(NovaPalette.cardSolid)
    }
}

@MainActor
private struct PlacePhotoLightboxView: View {
    let photo: PlacePhoto
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                Spacer()
                AsyncImage(url: photo.fullURL) { phase in
                    switch phase {
                    case .empty:
                        ProgressView()
                    case let .success(image):
                        image
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    case .failure:
                        Image(systemName: "photo")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)
                    @unknown default:
                        EmptyView()
                    }
                }
                .padding(.horizontal)
                Spacer()
                VStack(spacing: 6) {
                    Text(photo.author)
                        .font(.subheadline.weight(.semibold))
                    Text(photo.license)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let source = photo.sourceURL {
                        Link("Wikimedia Commons", destination: source)
                            .font(.caption.weight(.semibold))
                    }
                }
                .padding(.bottom, 16)
            }
            .navigationTitle("Photo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

private struct NativePlaceCard: UIViewControllerRepresentable {
    let item: MKMapItem
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator { Coordinator(dismiss: dismiss) }

    func makeUIViewController(context: Context) -> MKMapItemDetailViewController {
        let controller = MKMapItemDetailViewController(mapItem: item, displaysMap: true)
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: MKMapItemDetailViewController, context: Context) {}

    @MainActor
    final class Coordinator: NSObject, MKMapItemDetailViewControllerDelegate {
        let dismiss: DismissAction

        init(dismiss: DismissAction) { self.dismiss = dismiss }

        func mapItemDetailViewControllerDidFinish(_ detailViewController: MKMapItemDetailViewController) {
            dismiss()
        }
    }
}

private struct LookAroundViewer: View {
    let scene: MKLookAroundScene
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            LookAroundCanvas(scene: scene)
                .navigationTitle("Look Around")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.large])
    }
}

private struct LookAroundCanvas: UIViewControllerRepresentable {
    let scene: MKLookAroundScene

    func makeUIViewController(context: Context) -> MKLookAroundViewController {
        MKLookAroundViewController(scene: scene)
    }

    func updateUIViewController(_ controller: MKLookAroundViewController, context: Context) {}
}
