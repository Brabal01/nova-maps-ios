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

    let selection: MapSelection
    let map: MapEngine
    let library: LocalLibrary
    let units: DistanceUnits
    let onRoute: () -> Void
    let onClose: () -> Void
    @Environment(\.locale) private var locale
    @State private var sheet: Sheet?
    @State private var savedRole = SavedPinRole.favorite
    @State private var isSaving = false
    @State private var pinName = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(selection.title)
                        .font(.title2.weight(.bold))
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("placeTitle")
                    if let address = selection.item?.placemark.title, !address.isEmpty {
                        Text(address).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 10)
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .frame(width: 44, height: 44)
                        .background(.primary.opacity(0.06), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close place")
            }

            Button("Directions", systemImage: "point.topleft.down.to.point.bottomright.curvepath", action: onRoute)
                .buttonStyle(.borderedProminent)
                .frame(minHeight: 44)
                .accessibilityIdentifier("directionsForPlace")

            Button {
                UIPasteboard.general.string = selection.point.copyText
            } label: {
                Label(selection.point.displayText(locale: locale), systemImage: "document.on.document")
                    .font(.subheadline.monospacedDigit())
                    .frame(minHeight: 44)
            }
            .accessibilityLabel("Copy coordinates")
            .accessibilityValue(Text(selection.point.displayText(locale: locale)))

            if let item = selection.item {
                if let phone = item.phoneNumber, !phone.isEmpty {
                    if let dial = dialURL(phone) {
                        Link(destination: dial) { Label(phone, systemImage: "phone").frame(minHeight: 44) }
                    } else {
                        Label(phone, systemImage: "phone")
                    }
                }
                if let url = item.url, ["http", "https"].contains(url.scheme?.lowercased() ?? "") {
                    Link(destination: url) { Label("Website", systemImage: "safari").frame(minHeight: 44) }
                }
                Button("More place information", systemImage: "info.circle") { sheet = .more }
                    .frame(minHeight: 44)
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) { placeActions }
                VStack(alignment: .leading, spacing: 0) { placeActions }
            }

            if let origin = map.measurementOrigin {
                let distance = origin.distance(to: selection.point)
                if origin == selection.point {
                    Text("Choose a second point").font(.subheadline)
                } else {
                    Text("Straight-line distance: \(units.format(meters: distance, locale: locale))")
                        .font(.subheadline.weight(.semibold))
                }
                Button("End measurement") { map.measurementOrigin = nil }.frame(minHeight: 44)
            }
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
                LookAroundSheet(point: selection.point)
            }
        }
    }

    @ViewBuilder
    private var placeActions: some View {
        Button("Look Around", systemImage: "binoculars") { sheet = .lookAround }
            .frame(minHeight: 44)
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
                Label("Save place", systemImage: "bookmark").frame(minHeight: 44)
            }
        }
        if map.measurementOrigin == nil {
            Button("Measure distance", systemImage: "ruler") { map.measurementOrigin = selection.point }
                .frame(minHeight: 44)
        }
    }

    private func dialURL(_ phone: String) -> URL? {
        let digits = phone.filter { $0 == "+" || ($0.isASCII && $0.isNumber) }
        guard digits.contains(where: \.isNumber) else { return nil }
        return URL(string: "tel:\(digits)")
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

private struct LookAroundSheet: View {
    private enum Status {
        case loading, available(MKLookAroundScene), noImagery, unavailable
    }

    let point: GeoPoint
    @Environment(\.dismiss) private var dismiss
    @State private var status: Status = .loading
    @State private var request: MKLookAroundSceneRequest?

    var body: some View {
        NavigationStack {
            Group {
                switch status {
                case .loading: ProgressView("Loading Look Around")
                case let .available(scene): LookAroundCanvas(scene: scene)
                case .noImagery: ContentUnavailableView("No Look Around coverage here", systemImage: "binoculars")
                case .unavailable: ContentUnavailableView("Look Around is unavailable", systemImage: "exclamationmark.triangle")
                }
            }
            .navigationTitle("Look Around")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .task {
            let request = MKLookAroundSceneRequest(coordinate: point.coordinate)
            self.request = request
            defer { self.request = nil }
            do {
                let scene = try await request.scene
                guard !Task.isCancelled else { return }
                status = scene.map(Status.available) ?? .noImagery
            } catch {
                guard !Task.isCancelled else { return }
                status = .unavailable
                Diagnostics.map.debug("Look Around failed, error code \((error as NSError).code, privacy: .public)")
            }
        }
        .onDisappear { request?.cancel() }
    }
}

private struct LookAroundCanvas: UIViewControllerRepresentable {
    let scene: MKLookAroundScene

    func makeUIViewController(context: Context) -> MKLookAroundViewController {
        MKLookAroundViewController(scene: scene)
    }

    func updateUIViewController(_ controller: MKLookAroundViewController, context: Context) {}
}
