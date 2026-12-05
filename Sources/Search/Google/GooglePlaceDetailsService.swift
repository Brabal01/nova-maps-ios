import Foundation
import Observation

#if DEBUG
/// Debug-only Google transport fixture. SEC-001 removed all Release construction paths.
/// It carries counters and sanitised states only: never queries, coordinates or payloads.
@MainActor @Observable
final class GooglePlacesStatusStore {
    enum State: String, Equatable {
        case idle
        case selected
        case connecting
        case active
        case empty
        case unsupported
        case unavailable
        case restricted
        case fallback
    }

    static let shared = GooglePlacesStatusStore()

    private(set) var state: State = .idle
    private(set) var lastOutcome: String?
    private(set) var resultCount = 0
    private(set) var convertedCount = 0
    private(set) var fallbackProvider: String?
    private(set) var photoCount = 0
    private(set) var diagnostics = GooglePlacesDiagnostics()

    func reset() {
        state = .idle
        lastOutcome = nil
        resultCount = 0
        convertedCount = 0
        fallbackProvider = nil
        photoCount = 0
        diagnostics = GooglePlacesDiagnostics()
    }

    func selected() {
        if state != .active, state != .fallback { state = .selected }
    }

    func recordConnecting() {
        state = .connecting
    }

    func recordSuccess(records: Int, converted: Int, diagnostics: GooglePlacesDiagnostics) {
        state = converted > 0 ? .active : .unsupported
        resultCount = records
        convertedCount = converted
        fallbackProvider = nil
        lastOutcome = converted > 0 ? "google:\(converted)" : "google:unconverted"
        self.diagnostics = diagnostics
    }

    func recordEmpty(diagnostics: GooglePlacesDiagnostics) {
        state = .empty
        resultCount = 0
        convertedCount = 0
        lastOutcome = "google:empty"
        self.diagnostics = diagnostics
    }

    func recordFailure(_ error: GooglePlacesError, diagnostics: GooglePlacesDiagnostics) {
        state = error == .restricted ? .restricted : .unavailable
        lastOutcome = "google:\(error)"
        self.diagnostics = diagnostics
    }

    func recordFallback(provider: String, diagnostics: GooglePlacesDiagnostics) {
        state = .fallback
        fallbackProvider = provider
        lastOutcome = "fallback:\(provider)"
        self.diagnostics = diagnostics
    }

    func recordPhotos(count: Int, diagnostics: GooglePlacesDiagnostics, failure: String? = nil) {
        photoCount = count
        self.diagnostics = diagnostics
        if let failure {
            self.diagnostics.detailsUnavailableReason = failure
        }
    }
}

/// Loads Google place photographs for the place currently shown in the detail panel.
/// Everything is memory only, bounded, and cancelled as soon as the selected place changes.
@MainActor @Observable
final class GooglePlaceDetailsService {
    enum Status: Equatable {
        case idle
        case loading
        case loaded
        case unavailable
    }

    private struct CacheEntry {
        let photos: [GooglePhoto]
        let storedAt: Date
    }

    @ObservationIgnored private static var cache: [String: CacheEntry] = [:]
    @ObservationIgnored private static let cacheTTL: TimeInterval = 600
    @ObservationIgnored private static let maximumEntries = 32
    @ObservationIgnored private let client: GooglePlacesClient
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var loadedFeatureID: String?

    private(set) var status: Status = .idle
    private(set) var photos: [GooglePhoto] = []
    private(set) var lastFailure: String?

    init(client: GooglePlacesClient? = nil) {
        self.client = client ?? GooglePlacesClient()
    }

    /// Loads the first gallery page for the record. A failure only changes `status`; the record's
    /// other fields and routing remain fully available.
    func load(record: GooglePlaceRecord?, includePhotos: Bool = true) {
        cancel()
        photos = []
        lastFailure = nil
        guard includePhotos, let featureID = record?.featureID, !featureID.isEmpty else {
            status = .idle
            return
        }
        if let cached = Self.cache[featureID], Date().timeIntervalSince(cached.storedAt) < Self.cacheTTL {
            loadedFeatureID = featureID
            photos = cached.photos
            status = cached.photos.isEmpty ? .unavailable : .loaded
            GooglePlacesStatusStore.shared.recordPhotos(
                count: cached.photos.count,
                diagnostics: GooglePlacesStatusStore.shared.diagnostics
            )
            return
        }

        status = .loading
        loadedFeatureID = featureID
        GooglePlacesStatusStore.shared.selected()
        task = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let page = try await self.client.photos(featureID: featureID, count: 50)
                let diagnostics = await self.client.diagnostics
                guard !Task.isCancelled, self.loadedFeatureID == featureID else { return }
                if Self.cache.count >= Self.maximumEntries { Self.cache.removeAll() }
                Self.cache[featureID] = CacheEntry(photos: page.photos, storedAt: Date())
                self.photos = page.photos
                self.status = page.photos.isEmpty ? .unavailable : .loaded
                GooglePlacesStatusStore.shared.recordPhotos(count: page.photos.count, diagnostics: diagnostics)
            } catch {
                let diagnostics = await self.client.diagnostics
                guard !Task.isCancelled, self.loadedFeatureID == featureID else { return }
                self.photos = []
                self.status = .unavailable
                self.lastFailure = String(describing: error)
                GooglePlacesStatusStore.shared.recordPhotos(
                    count: 0, diagnostics: diagnostics, failure: String(describing: error)
                )
            }
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
        loadedFeatureID = nil
        status = .idle
    }

    static func clearCache() {
        cache.removeAll()
    }
}
#endif
