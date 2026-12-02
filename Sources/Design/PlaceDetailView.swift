import MapKit
import OSLog
import SwiftUI
import UIKit

@MainActor
struct PlaceDetailView: View {
    private enum Sheet: String, Identifiable {
        case more, lookAround
        var id: String { rawValue }
    }

    private enum Imagery {
        case loading, available(MKLookAroundScene), noCoverage, failed
    }

    let selection: MapSelection
    let map: MapEngine
    let library: LocalLibrary
    let units: DistanceUnits
    let onRoute: () -> Void
    let onMeasure: () -> Void

    @Environment(\.locale) private var locale
    @State private var sheet: Sheet?
    @State private var imagery: Imagery = .loading
    @State private var savedRole = SavedPinRole.favorite
    @State private var isSaving = false
    @State private var pinName = ""
    @State private var copiedCoordinates = false

    private var category: PlaceCategory? {
        selection.item.flatMap { item in
            PlaceCategory.allCases.first { category in
                category.mapKitCategories.contains { $0 == item.pointOfInterestCategory }
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            heading
            actionBar
            imageryContent
            informationCard
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .alert("Save place", isPresented: $isSaving) {
            TextField("Name (optional)", text: $pinName)
            Button("Cancel", role: .cancel) {}
            Button("Save") {
                if let reference = selection.reference {
                    library.save(reference: reference, name: pinName, role: savedRole)
                    NovaHaptics.success()
                }
            }
        }
        .sheet(item: $sheet) { requested in
            switch requested {
            case .more:
                if let item = selection.item { NativePlaceCard(item: item) }
            case .lookAround:
                if case let .available(scene) = imagery { LookAroundViewer(scene: scene) }
            }
        }
        .task(id: selection.id) { await loadImagery() }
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
                Menu {
                    ForEach(SavedPinRole.allCases, id: \.self) { role in
                        Button {
                            pinName = selection.title
                            savedRole = role
                            isSaving = true
                        } label: {
                            Label(role.title, systemImage: role.symbol)
                        }
                    }
                } label: {
                    secondaryActionTile(title: "Save", icon: "bookmark.fill", tint: .orange)
                }
                .accessibilityLabel("Save place")
            }

            if let shareURL {
                ShareLink(item: shareURL) {
                    secondaryActionTile(title: "Share", icon: "square.and.arrow.up", tint: NovaPalette.accent)
                }
            }

            if let item = selection.item,
               let phone = item.phoneNumber, let dial = dialURL(phone) {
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

            if let item = selection.item {
                if let address = item.placemark.title, address != PlaceResult.shortAddress(of: item) {
                    infoRow(icon: "mappin.and.ellipse", tint: .red, text: Text(address))
                    Divider().padding(.leading, 48)
                }
                if let phone = item.phoneNumber, !phone.isEmpty {
                    if let dial = dialURL(phone) {
                        Link(destination: dial) {
                            infoRow(icon: "phone.fill", tint: .green, text: Text(phone), showsChevron: true)
                        }
                    } else {
                        infoRow(icon: "phone.fill", tint: .green, text: Text(phone))
                    }
                    Divider().padding(.leading, 48)
                }
                if let url = item.url, ["http", "https"].contains(url.scheme?.lowercased() ?? "") {
                    Link(destination: url) {
                        infoRow(icon: "safari.fill", tint: .blue, text: Text("Website"), showsChevron: true)
                    }
                    Divider().padding(.leading, 48)
                }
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

    private var shareURL: URL? {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "maps.apple.com"
        components.path = "/"
        components.queryItems = [URLQueryItem(name: "ll", value: selection.point.copyText)]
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
