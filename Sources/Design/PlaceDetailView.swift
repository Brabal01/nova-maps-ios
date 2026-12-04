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

    @Environment(\.locale) private var locale
    @State private var sheet: Sheet?
    @State private var imagery: Imagery = .loading
    @State private var enrichment = PlaceEnrichmentService()
    @State private var google = GooglePlaceDetailsService()
    @State private var hoursExpanded = false
    @State private var copiedCoordinates = false

    private var category: PlaceCategory? {
        selection.item.flatMap { item in
            PlaceCategory.allCases.first { category in
                category.mapKitCategories.contains { $0 == item.pointOfInterestCategory }
            }
        }
    }

    private var effectivePhone: String? {
        if let googleNumber = selection.googleRecord?.phone, !googleNumber.isEmpty { return googleNumber }
        if let applePhone = selection.item?.phoneNumber, !applePhone.isEmpty { return applePhone }
        return enrichment.details?.phone
    }

    private var effectiveWebsite: URL? {
        if let googleWebsite = selection.googleRecord?.website,
           let url = URL(string: googleWebsite),
           ["http", "https"].contains(url.scheme?.lowercased() ?? "") {
            return url
        }
        if let appleURL = selection.item?.url,
           ["http", "https"].contains(appleURL.scheme?.lowercased() ?? "") {
            return appleURL
        }
        return enrichment.details?.website
    }

    /// Google photographs converted to the existing gallery model, with explicit attribution.
    private var googleGalleryPhotos: [PlacePhoto] {
        google.photos.map { photo in
            PlacePhoto(
                id: "google-\(photo.id)",
                thumbnailURL: photo.resized(width: 440, height: 300),
                fullURL: photo.resized(width: 1_200, height: 900),
                author: photo.author ?? "Google",
                license: "Google Maps",
                sourceURL: nil
            )
        }
    }

    private var googleOpeningState: Bool? { selection.googleRecord?.openingHours?.isOpen() }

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
            actionBar
            if let record = selection.googleRecord {
                googleSummaryCard(record)
            }
            if !googleGalleryPhotos.isEmpty {
                photoGallery(googleGalleryPhotos)
            } else if let photos = enrichment.details?.photos, !photos.isEmpty {
                photoGallery(photos)
            }
            if let hours = selection.googleRecord?.openingHours {
                googleHoursCard(hours)
            } else if let hours = enrichment.details?.openingHours {
                openingHoursCard(hours)
            }
            if let description = selection.googleRecord?.description, !description.isEmpty {
                descriptionCard(description, source: "Google")
            } else if let description = enrichment.details?.description, !description.isEmpty {
                descriptionCard(description, source: enrichment.details?.descriptionSource)
            }
            if let record = selection.googleRecord,
               !record.accessibility.isEmpty || !record.amenities.isEmpty {
                googleAttributesStrip(record)
            } else if let amenities = enrichment.details?.amenities, !amenities.isEmpty {
                amenitiesStrip(amenities)
            }
            imageryContent
            informationCard
            externalMapsCard
            attributionFooter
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
            async let lookAroundTask: Void = loadImagery()
            if let settings {
                enrichment.enrich(selection: selection, settings: settings, isOffline: isOffline)
            }
            google.load(record: selection.googleRecord,
                        includePhotos: !isOffline && !(settings?.lowDataMode ?? false))
            await lookAroundTask
        }
        .onChange(of: enrichment.details?.openingHours) { _, hours in
            VerifiedPlaceHoursStore.store(hours, for: selection)
        }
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
        VStack(alignment: .leading, spacing: 7) {
            Text(selection.title)
                .font(.title2.weight(.bold))
                .foregroundStyle(.primary)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("placeTitle")

            HStack(spacing: 8) {
                if let category {
                    let tint = Color(uiColor: category.markerTint)
                    HStack(spacing: 5) {
                        Image(systemName: category.symbol)
                            .font(.caption.weight(.bold))
                        Text(category.title)
                            .font(.caption.weight(.bold))
                    }
                    .foregroundStyle(tint)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(tint.opacity(0.14), in: Capsule())
                }

                if let hours = enrichment.details?.openingHours {
                    openingStatusBadge(hours.state)
                }

                if let origin = map.routingLocation() {
                    HStack(spacing: 4) {
                        Image(systemName: "location.fill")
                            .font(.caption2)
                        Text(units.format(meters: origin.distance(to: selection.point), locale: locale))
                            .font(.caption.weight(.semibold).monospacedDigit())
                    }
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(NovaPalette.inset, in: Capsule())
                }
            }

            if let item = selection.item, let address = PlaceResult.shortAddress(of: item), !address.isEmpty {
                Text(address)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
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
        HStack(spacing: 9) {
            Button(action: {
                NovaHaptics.impact(.light)
                onRoute()
            }) {
                VStack(spacing: 4) {
                    Image(systemName: "arrow.triangle.turn.up.right.diamond.fill")
                        .font(.body.weight(.bold))
                    Text("Directions")
                        .font(.caption.weight(.bold))
                        .lineLimit(1)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(NovaPalette.accentGradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .shadow(color: NovaPalette.accent.opacity(0.28), radius: 8, y: 3)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("directionsForPlace")

            if selection.reference != nil {
                Button {
                    NovaHaptics.selection()
                    sheet = .save
                } label: {
                    secondaryActionTile(title: "Save", icon: "bookmark.fill", tint: .orange)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Save place")
                .accessibilityIdentifier("savePlaceButton")
            }

            if let shareURL {
                ShareLink(item: shareURL) {
                    secondaryActionTile(title: "Share", icon: "square.and.arrow.up", tint: NovaPalette.accent)
                }
            }

            if let phone = effectivePhone, let dial = dialURL(phone) {
                Link(destination: dial) {
                    secondaryActionTile(title: "Call", icon: "phone.fill", tint: NovaPalette.positive)
                }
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
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, minHeight: 56)
        .novaGlassCard(radius: 16)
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

    private func googleSummaryCard(_ record: GooglePlaceRecord) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                if let rating = record.rating {
                    HStack(spacing: 4) {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                        Text(String(format: "%.1f", rating))
                            .font(.subheadline.weight(.bold).monospacedDigit())
                        if let count = record.reviewCount {
                            Text("(\(count.formatted()))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Google rating")
                    .accessibilityIdentifier("googleRating")
                }
                if let status = record.openStatus, !status.isEmpty {
                    googleOpenBadge(status)
                } else if let open = googleOpeningState {
                    googleOpenBadge(open ? String(localized: "Open") : String(localized: "Closed"))
                }
                Spacer(minLength: 0)
                if let price = record.priceLevel, !price.isEmpty {
                    Text(price)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                }
            }

            if let category = record.category, !category.isEmpty {
                Text(category)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if google.status == .loading {
                HStack(spacing: 6) {
                    ProgressView()
                        .controlSize(.mini)
                    Text("Loading Google photos")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            } else if google.status == .unavailable {
                Text("Google photos are not available for this place")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .accessibilityIdentifier("googlePhotosUnavailable")
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .novaGlassCard(radius: 18)
    }

    private func googleOpenBadge(_ text: String) -> some View {
        let lower = text.lowercased()
        let closed = lower.hasPrefix("zav") || lower.hasPrefix("clos")
        let color = closed ? NovaPalette.critical : NovaPalette.positive
        return Text(text)
            .font(.caption.weight(.bold))
            .foregroundStyle(color)
            .lineLimit(1)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(color.opacity(0.14), in: Capsule())
    }

    private func googleHoursCard(_ hours: GoogleOpeningHours) -> some View {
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
                        Text("Google")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: hoursExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("googleOpeningHours")

            if hoursExpanded {
                Divider()
                VStack(spacing: 6) {
                    ForEach(hours.sortedDays) { day in
                        HStack {
                            Text(day.name)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(day.ranges.isEmpty ? String(localized: "Closed") : day.summary)
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundStyle(day.ranges.isEmpty ? Color.secondary : Color.primary)
                        }
                    }
                }
            }
        }
        .padding(14)
        .novaGlassCard(radius: 18)
    }

    private func googleAttributesStrip(_ record: GooglePlaceRecord) -> some View {
        let labels = Array(Set(record.accessibility + record.amenities)).sorted()
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(labels, id: \.self) { label in
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(NovaPalette.positive)
                        Text(label)
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .novaGlassCard(radius: 12)
                }
            }
        }
        .accessibilityIdentifier("googleAttributes")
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
            if let googleURL = googleMapsURL {
                Link(destination: googleURL) {
                    HStack(spacing: 6) {
                        Image(systemName: "globe")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.green)
                        Text("Open in Google Maps")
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

    private var googleMapsURL: URL? {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "www.google.com"
        components.path = "/maps/search/"
        components.queryItems = [
            URLQueryItem(name: "api", value: "1"),
            URLQueryItem(name: "query", value: "\(selection.title) \(selection.point.copyText)")
        ]
        return components.url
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
