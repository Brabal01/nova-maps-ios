import Foundation
import ImageIO
import Observation
import SwiftUI
import UIKit

/// Downloads and downsamples an authorized thumbnail to the real slot size.
///
/// A result row must never decode a full resolution image, and the same image is reused
/// across rows and between the search list and the place detail.
@MainActor
final class PlaceThumbnailLoader {
    static let shared = PlaceThumbnailLoader()

    private var images: [URL: UIImage] = [:]
    private var tasks: [URL: Task<UIImage?, Never>] = [:]
    private static let maximumCachedImages = 48

    func image(for url: URL, maxPixelSize: CGFloat) async -> UIImage? {
        if let cached = images[url] { return cached }
        if let task = tasks[url] { return await task.value }
        let task = Task<UIImage?, Never> { [weak self] in
            defer { self?.tasks[url] = nil }
            guard !Task.isCancelled,
                  let (data, response) = try? await URLSession.shared.data(from: url),
                  let http = response as? HTTPURLResponse,
                  (200..<300).contains(http.statusCode) else { return nil }
            return Self.downsample(data: data, maxPixelSize: maxPixelSize)
        }
        tasks[url] = task
        let image = await task.value
        if let image {
            if images.count >= Self.maximumCachedImages { images.removeAll() }
            images[url] = image
        }
        return image
    }

    /// Downsamples to the real slot size so a row never decodes a full resolution image.
    nonisolated static func downsample(data: Data, maxPixelSize: CGFloat) -> UIImage? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions) else { return nil }
        let maxDimension = max(1, Int(maxPixelSize))
        let thumbnailOptions = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxDimension
        ] as CFDictionary
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions) else { return nil }
        return UIImage(cgImage: image)
    }
}

/// Supplies authorized thumbnails for search result rows.
///
/// An image is only attached to a result with an exact OpenStreetMap identity, and the image
/// itself comes from Wikimedia Commons, so its author and its license are always known. A
/// result without an authorized image keeps the category artwork and the row layout never
/// changes.
///
/// The provider is deliberately bounded:
/// - one narrow OpenStreetMap lookup for the whole visible window, not one per row,
/// - a small window of visible rows,
/// - a per-session request budget,
/// - in-flight de-duplication and a shared cache with the place detail,
/// - a short negative cache so a confirmed miss is not repeated on every scroll.
@MainActor @Observable
final class PlacePhotoProvider {
    /// The resolved thumbnail per result identity.
    private(set) var photos: [UUID: PlacePhoto] = [:]
    /// Identities that were looked up and produced no authorized image.
    private(set) var resolvedMisses: Set<UUID> = []

    @ObservationIgnored private static let maximumWindowSize = 4
    @ObservationIgnored private static let sessionRequestBudget = 24
    @ObservationIgnored private var issuedRequests = 0
    @ObservationIgnored private var windowToken = UUID()
    @ObservationIgnored private var inFlight: Set<UUID> = []
    @ObservationIgnored private let enrichment: PlaceEnrichmentService

    static let shared = PlacePhotoProvider()

    init(enrichment: PlaceEnrichmentService? = nil) {
        self.enrichment = enrichment ?? PlaceEnrichmentService()
    }

    /// The number of network lookups this provider issued in the current session.
    var issuedRequestCount: Int { issuedRequests }

    /// Resolves the thumbnails for a bounded window of visible results.
    ///
    /// The window is limited to the first rows of the committed result batch. A new window
    /// supersedes the previous one, so a late response from an older query can never change the
    /// current result order, the map viewport or the focus.
    func prepareWindow(_ results: [PlaceResult]) async {
        let window = Array(results.prefix(Self.maximumWindowSize))
        guard !window.isEmpty else { return }
        let token = UUID()
        windowToken = token

        var identities: [OSMObjectIdentity] = []
        var identityByResult: [UUID: OSMObjectIdentity] = [:]
        for result in window {
            guard photos[result.id] == nil, !resolvedMisses.contains(result.id) else { continue }
            guard let identity = PlaceEnrichmentPolicy.exactOSMIdentity(for: result) else {
                resolvedMisses.insert(result.id)
                continue
            }
            let object = OSMObjectIdentity(kind: identity.kind, id: identity.id)
            identities.append(object)
            identityByResult[result.id] = object
        }
        guard !identities.isEmpty else { return }
        guard issuedRequests < Self.sessionRequestBudget else { return }

        issuedRequests += 1
        let resolved = await enrichment.resolvedPhotos(for: identities)
        guard windowToken == token else { return }

        for (resultID, identity) in identityByResult {
            if let photo = resolved[identity.key] {
                photos[resultID] = photo
            } else {
                resolvedMisses.insert(resultID)
            }
        }
        if photos.count > 64 { photos.removeAll() }
        if resolvedMisses.count > 128 { resolvedMisses.removeAll() }
    }

    /// The resolved thumbnail for a result, if one was authorized.
    func photo(for resultID: UUID) -> PlacePhoto? {
        photos[resultID]
    }

    /// Drops every pending window so a new query never mixes with an older one.
    func reset() {
        windowToken = UUID()
        photos.removeAll()
        resolvedMisses.removeAll()
        inFlight.removeAll()
    }
}

/// The result artwork slot.
///
/// The category artwork is always the base layer, so a missing or failed image keeps the row
/// unchanged instead of shifting the layout.
@MainActor
struct PlaceResultThumbnail: View {
    let place: PlaceResult
    let tint: Color
    var size: CGFloat = 52

    @Environment(\.colorScheme) private var scheme
    @State private var image: UIImage?

    private var photo: PlacePhoto? {
        PlacePhotoProvider.shared.photo(for: place.id)
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [tint.opacity(scheme == .dark ? 0.85 : 0.92), tint.opacity(0.55)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Image(systemName: place.symbol)
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(.white)

            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(scheme == .dark ? 0.14 : 0.22), lineWidth: 0.75)
        )
        .task(id: photo?.id) {
            guard let url = photo?.thumbnailURL else {
                image = nil
                return
            }
            let loaded = await PlaceThumbnailLoader.shared.image(for: url, maxPixelSize: size * 3)
            guard !Task.isCancelled else { return }
            image = loaded
        }
        .accessibilityHidden(true)
    }
}
