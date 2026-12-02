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

    var body: some View {
        VStack(alignment: .leading, spacing: NovaLayout.spacing) {
            heading
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { actions }
                VStack(alignment: .leading, spacing: 5) { actions }
            }
            imageryContent
            DisclosureGroup("Place information") { information }
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: NovaLayout.tap)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .alert("Save place", isPresented: $isSaving) {
            TextField("Name (optional)", text: $pinName)
            Button("Cancel", role: .cancel) {}
            Button("Save") {
                if let reference = selection.reference {
                    library.save(reference: reference, name: pinName, role: savedRole)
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
        VStack(alignment: .leading, spacing: 5) {
            Text(selection.title)
                .font(.title.weight(.bold))
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("placeTitle")
            if let category = selection.item.flatMap({ item in
                PlaceCategory.allCases.first { category in
                    category.mapKitCategories.contains { $0 == item.pointOfInterestCategory }
                }
            }) {
                Label {
                    Text(category.title)
                } icon: {
                    Image(systemName: category.symbol).foregroundStyle(Color(uiColor: category.markerTint))
                }
                .font(.subheadline.weight(.semibold))
            }
            if let item = selection.item, let address = PlaceResult.shortAddress(of: item), !address.isEmpty {
                Text(address).font(.subheadline).foregroundStyle(.secondary)
            }
            if let origin = map.routingLocation() {
                Text(units.format(meters: origin.distance(to: selection.point), locale: locale))
                    .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var actions: some View {
        Button(action: onRoute) {
            Label("Directions", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                .font(.body.weight(.semibold))
                .padding(.horizontal, 14)
                .novaHitTarget()
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.roundedRectangle(radius: NovaLayout.radius))
        .accessibilityIdentifier("directionsForPlace")
        if selection.reference != nil {
            Menu {
                ForEach(SavedPinRole.allCases, id: \.self) { role in
                    Button {
                        pinName = ""
                        savedRole = role
                        isSaving = true
                    } label: {
                        Label(role.title, systemImage: role.symbol)
                    }
                }
            } label: {
                Label("Save place", systemImage: "bookmark").labelStyle(.iconOnly)
                    .novaHitTarget()
                    .background(NovaPalette.inset, in: Circle())
            }
        }
        if let shareURL {
            ShareLink(item: shareURL) {
                Label("Share", systemImage: "square.and.arrow.up").labelStyle(.iconOnly)
                    .novaHitTarget()
                    .background(NovaPalette.inset, in: Circle())
            }
        }
        if let item = selection.item,
           let phone = item.phoneNumber, let dial = dialURL(phone) {
            Link(destination: dial) {
                Label("Call", systemImage: "phone").labelStyle(.iconOnly)
                    .novaHitTarget()
                    .background(NovaPalette.inset, in: Circle())
            }
        }
    }

    @ViewBuilder
    private var imageryContent: some View {
        switch imagery {
        case .loading:
            ProgressView("Loading Look Around").font(.footnote)
        case let .available(scene):
            VStack(alignment: .leading, spacing: 3) {
                LookAroundPreview(initialScene: scene, allowsNavigation: false)
                    .frame(height: 126)
                    .clipShape(RoundedRectangle(cornerRadius: NovaLayout.radius))
                Button("Look Around", systemImage: "binoculars") { sheet = .lookAround }.novaHitTarget()
            }
        case .noCoverage:
            Text("No Look Around coverage here").font(.footnote).foregroundStyle(.secondary)
        case .failed:
            Text("Look Around is unavailable").font(.footnote).foregroundStyle(.secondary)
        }
    }

    private var information: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let item = selection.item {
                if let address = item.placemark.title, address != PlaceResult.shortAddress(of: item) {
                    Text(address).foregroundStyle(.secondary).padding(.top, 4)
                }
                if let phone = item.phoneNumber, !phone.isEmpty {
                    if let dial = dialURL(phone) {
                        Link(destination: dial) { Label(phone, systemImage: "phone").novaHitTarget() }
                    } else {
                        Label(phone, systemImage: "phone")
                    }
                }
                if let url = item.url, ["http", "https"].contains(url.scheme?.lowercased() ?? "") {
                    Link(destination: url) { Label("Website", systemImage: "safari").novaHitTarget() }
                }
                Button("More place information", systemImage: "info.circle") { sheet = .more }.novaHitTarget()
            }
            Button {
                UIPasteboard.general.string = selection.point.copyText
            } label: {
                Label(selection.point.displayText(locale: locale), systemImage: "document.on.document")
                    .font(.subheadline.monospacedDigit())
                    .novaHitTarget()
            }
            .accessibilityLabel("Copy coordinates")
            .accessibilityValue(Text(selection.point.displayText(locale: locale)))

            Button("Measure distance", systemImage: "ruler", action: onMeasure)
                .novaHitTarget()
                .accessibilityIdentifier("startMeasurement")
        }
        .font(.subheadline)
        .frame(maxWidth: .infinity, alignment: .leading)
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
