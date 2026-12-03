import Foundation
import OSLog

@MainActor
final class CompositeRoutingProvider: RoutingProvider {
    private let apple: any RoutingProvider
    private let valhalla: any RoutingProvider
    private let osrm: any RoutingProvider
    private let transitous: any RoutingProvider
    private let preferredProvider: () -> RoutingProviderKind
    private let allowFallback: () -> Bool

    init(
        apple: (any RoutingProvider)? = nil,
        valhalla: (any RoutingProvider)? = nil,
        osrm: (any RoutingProvider)? = nil,
        transitous: (any RoutingProvider)? = nil,
        preferredProvider: @escaping () -> RoutingProviderKind = { RoutingSettingsStore.preferredProvider() },
        allowFallback: @escaping () -> Bool = { RoutingSettingsStore.fallbackEnabled() }
    ) {
        self.apple = apple ?? AppleRoutingProvider()
        self.valhalla = valhalla ?? ValhallaRoutingProvider()
        self.osrm = osrm ?? OSRMRoutingProvider()
        self.transitous = transitous ?? TransitousRoutingProvider()
        self.preferredProvider = preferredProvider
        self.allowFallback = allowFallback
    }

    func options(for request: LegRequest) async throws -> [LegOption] {
        let chain = providerChain(for: request.mode)
        guard let primaryKind = chain.first else { throw RoutingIssue.unsupportedMode }
        var lastError: Error = RoutingIssue.unavailable

        for (index, kind) in chain.enumerated() {
            if index > 0 && !allowFallback() { break }
            try Task.checkCancellation()
            do {
                let rawOptions = try await provider(for: kind).options(for: request)
                let normalized = rawOptions.compactMap { option -> LegOption? in
                    let validated = RouteValidator.normalize(option, start: request.start, end: request.end, rejectStraightLine: true)
                    guard var clean = validated.option else { return nil }
                    let unhonored = Self.unhonoredPreferences(for: kind, mode: request.mode, preferences: request.preferences)
                    if index > 0 || !unhonored.isEmpty {
                        clean.providerMetadata = RouteProviderMetadata(
                            provider: kind,
                            fallbackFrom: index > 0 ? primaryKind : clean.providerMetadata.fallbackFrom,
                            dataQuality: clean.providerMetadata.dataQuality,
                            attribution: kind.attribution,
                            unhonoredPreferences: unhonored
                        )
                    }
                    return clean
                }
                if !normalized.isEmpty {
                    if index > 0 {
                        Diagnostics.map.notice("Routing fallback succeeded using \(kind.rawValue, privacy: .public) after \(primaryKind.rawValue, privacy: .public)")
                    }
                    return normalized
                }
                lastError = RoutingIssue.noRoute
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                lastError = error
                if let issue = error as? RoutingIssue, issue == .offline {
                    throw issue
                }
                Diagnostics.map.notice("Routing provider \(kind.rawValue, privacy: .public) failed, trying fallback")
            }
        }
        throw (lastError as? RoutingIssue) ?? RoutingIssue.unavailable
    }

    func providerChain(for mode: RouteMode) -> [RoutingProviderKind] {
        if mode == .transit {
            return [.transitous]
        }
        let preference = preferredProvider()
        switch preference {
        case .automatic:
            switch mode {
            case .driving, .walking:
                return [.apple, .valhalla, .osrm]
            case .cycling:
                if #available(iOS 26, *) {
                    return [.valhalla, .apple, .osrm]
                }
                return [.valhalla, .osrm]
            case .transit:
                return [.transitous]
            }
        case .apple:
            if mode == .cycling {
                if #available(iOS 26, *) { return [.apple, .valhalla, .osrm] }
                return [.valhalla, .osrm]
            }
            return [.apple, .valhalla, .osrm]
        case .valhalla:
            return [.valhalla, .osrm, .apple]
        case .osrm:
            return [.osrm, .valhalla, .apple]
        case .transitous:
            return [.apple, .valhalla, .osrm]
        }
    }

    static func unhonoredPreferences(for kind: RoutingProviderKind, mode: RouteMode, preferences: RoutePreferences) -> [String] {
        guard mode == .driving else { return [] }
        // OSRM public demo API does not support avoid_highways / avoid_tolls / avoid_ferries exclusions.
        if kind == .osrm {
            var lost: [String] = []
            if preferences.avoidHighways { lost.append("highways") }
            if preferences.avoidTolls { lost.append("tolls") }
            if preferences.avoidFerries { lost.append("ferries") }
            return lost
        }
        return []
    }

    private func provider(for kind: RoutingProviderKind) -> any RoutingProvider {
        switch kind {
        case .automatic, .apple: apple
        case .valhalla: valhalla
        case .osrm: osrm
        case .transitous: transitous
        }
    }
}

enum RoutingSettingsStore {
    static let providerKey = "routing.preferredProvider.v5"
    static let fallbackKey = "routing.fallbackEnabled.v5"

    static func preferredProvider(defaults: UserDefaults = .standard) -> RoutingProviderKind {
        guard let raw = defaults.string(forKey: providerKey),
              let kind = RoutingProviderKind(rawValue: raw) else { return .automatic }
        return kind
    }

    static func setPreferredProvider(_ kind: RoutingProviderKind, defaults: UserDefaults = .standard) {
        defaults.set(kind.rawValue, forKey: providerKey)
    }

    static func fallbackEnabled(defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: fallbackKey) as? Bool ?? true
    }

    static func setFallbackEnabled(_ enabled: Bool, defaults: UserDefaults = .standard) {
        defaults.set(enabled, forKey: fallbackKey)
    }
}
