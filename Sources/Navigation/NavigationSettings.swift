import Foundation
import Observation

@MainActor @Observable
final class NavigationSettings {
    enum SpeedUnits: String, CaseIterable, Codable {
        case automatic, kilometers, miles
    }

    enum SpeechLanguage: String, CaseIterable, Codable {
        case automatic, czech, english

        var code: String? {
            switch self {
            case .automatic: nil
            case .czech: "cs-CZ"
            case .english: "en-US"
            }
        }
    }

    struct Values: Codable, Equatable {
        var speedUnits: SpeedUnits = .automatic
        var voice: NavigationVoiceMode = .full
        var language: SpeechLanguage = .automatic
        var voiceIdentifier = ""
        var duckAudio = true
        var startsIn3D = true
        var automaticZoom = true
        var resumeCamera = true
        var resumeSeconds = 12.0
        var continueAtStops = true
        var fasterRoutes = true
        var fasterMinutes = 4.0
        var alternativeInterval = 180.0
        var parking = false
        var background = true
        /// Optional so existing stored settings decode unchanged; nil means Standard.
        var presentationMode: NavigationPresentationMode? = nil

        var resolvedPresentationMode: NavigationPresentationMode {
            presentationMode ?? .standard
        }
    }

    enum NavigationPresentationMode: String, CaseIterable, Codable, Hashable, Sendable {
        case minimal, standard, advanced

        var title: String {
            switch self {
            case .minimal: String(localized: "Minimal")
            case .standard: String(localized: "Standard")
            case .advanced: String(localized: "Advanced")
            }
        }

        var subtitle: String {
            switch self {
            case .minimal: String(localized: "Maximum map space and essential guidance")
            case .standard: String(localized: "Balanced everyday navigation")
            case .advanced: String(localized: "Additional road, lane and itinerary context")
            }
        }
    }

    enum LaneAdvanceTiming: String, CaseIterable, Codable, Hashable, Sendable {
        case early, normal, late

        var multiplier: Double {
            switch self {
            case .early: 1.3
            case .normal: 1.0
            case .late: 0.8
            }
        }

        var title: String {
            switch self {
            case .early: String(localized: "Early")
            case .normal: String(localized: "Normal")
            case .late: String(localized: "Late")
            }
        }
    }

    enum CameraWarningMode: String, CaseIterable, Codable, Hashable, Sendable {
        case adaptive, fixed

        var title: String {
            switch self {
            case .adaptive: String(localized: "Adaptive (recommended)")
            case .fixed: String(localized: "Fixed distance")
            }
        }
    }

    enum CameraWarningPreference: String, CaseIterable, Codable, Hashable, Sendable {
        case short, normal, long

        var multiplier: Double {
            switch self {
            case .short: 0.75
            case .normal: 1.0
            case .long: 1.3
            }
        }

        var title: String {
            switch self {
            case .short: String(localized: "Short")
            case .normal: String(localized: "Normal")
            case .long: String(localized: "Long")
            }
        }
    }

    struct RoadValues: Codable, Equatable {
        var enabled = false
        var showLimit = true
        var warnOverspeed = true
        var tolerance = 0.0
        var speakOverspeed = false
        var soundOverspeed = false
        var upcomingLimit = true
        var showRoadName = true
        var showStructures = true
        var showToll = true
        var showRestrictions = true
        var showLaneGuidance = true
        var laneVoice = true
        var laneAdvanceTiming: LaneAdvanceTiming = .normal
        var showHighwaySignboards = true
        var showMappedLaneLayout = true
        var showTrafficSignals = true
        var showStopSigns = true
        var showRailwayCrossings = true
        var fixedCameras = false
        var redLightCameras = false
        var averageSpeedZones = false
        var mobileCameras = false
        var cameraVisual = true
        var showCameraMarkers = true
        var radarMapEnabled = false
        var radarMapConsent: Bool?
        var allowsRadarMapData: Bool { radarMapConsent ?? enabled }
        var showAverageSpeed = true
        var cameraSound = false
        var cameraVoice = false
        var cameraWarningMode: CameraWarningMode = .adaptive
        var cameraWarningPreference: CameraWarningPreference = .normal
        /// Legacy/manual fixed lead. Preserved for users who deliberately set it.
        var cameraDistance = 150.0

        init() {}

        private enum CodingKeys: String, CodingKey {
            case enabled, showLimit, warnOverspeed, tolerance, speakOverspeed, soundOverspeed
            case upcomingLimit, showRoadName, showStructures, showToll
            case showRestrictions
            case showLaneGuidance, laneVoice, laneAdvanceTiming, showHighwaySignboards
            case showMappedLaneLayout
            case showTrafficSignals, showStopSigns, showRailwayCrossings
            case fixedCameras, redLightCameras, averageSpeedZones, mobileCameras, cameraVisual
            case showCameraMarkers, radarMapEnabled, radarMapConsent, showAverageSpeed, cameraSound, cameraVoice
            case cameraWarningMode, cameraWarningPreference, cameraDistance
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? false
            showLimit = try c.decodeIfPresent(Bool.self, forKey: .showLimit) ?? true
            warnOverspeed = try c.decodeIfPresent(Bool.self, forKey: .warnOverspeed) ?? true
            tolerance = try c.decodeIfPresent(Double.self, forKey: .tolerance) ?? 0.0
            speakOverspeed = try c.decodeIfPresent(Bool.self, forKey: .speakOverspeed) ?? false
            soundOverspeed = try c.decodeIfPresent(Bool.self, forKey: .soundOverspeed) ?? false
            upcomingLimit = try c.decodeIfPresent(Bool.self, forKey: .upcomingLimit) ?? true
            showRoadName = try c.decodeIfPresent(Bool.self, forKey: .showRoadName) ?? true
            showStructures = try c.decodeIfPresent(Bool.self, forKey: .showStructures) ?? true
            showToll = try c.decodeIfPresent(Bool.self, forKey: .showToll) ?? true
            showRestrictions = try c.decodeIfPresent(Bool.self, forKey: .showRestrictions) ?? true
            showLaneGuidance = try c.decodeIfPresent(Bool.self, forKey: .showLaneGuidance) ?? true
            laneVoice = try c.decodeIfPresent(Bool.self, forKey: .laneVoice) ?? true
            laneAdvanceTiming = try c.decodeIfPresent(LaneAdvanceTiming.self, forKey: .laneAdvanceTiming) ?? .normal
            showHighwaySignboards = try c.decodeIfPresent(Bool.self, forKey: .showHighwaySignboards) ?? true
            showMappedLaneLayout = try c.decodeIfPresent(Bool.self, forKey: .showMappedLaneLayout) ?? true
            showTrafficSignals = try c.decodeIfPresent(Bool.self, forKey: .showTrafficSignals) ?? true
            showStopSigns = try c.decodeIfPresent(Bool.self, forKey: .showStopSigns) ?? true
            showRailwayCrossings = try c.decodeIfPresent(Bool.self, forKey: .showRailwayCrossings) ?? true
            fixedCameras = try c.decodeIfPresent(Bool.self, forKey: .fixedCameras) ?? false
            redLightCameras = try c.decodeIfPresent(Bool.self, forKey: .redLightCameras) ?? false
            averageSpeedZones = try c.decodeIfPresent(Bool.self, forKey: .averageSpeedZones) ?? false
            mobileCameras = try c.decodeIfPresent(Bool.self, forKey: .mobileCameras) ?? false
            cameraVisual = try c.decodeIfPresent(Bool.self, forKey: .cameraVisual) ?? true
            showCameraMarkers = try c.decodeIfPresent(Bool.self, forKey: .showCameraMarkers) ?? true
            radarMapEnabled = try c.decodeIfPresent(Bool.self, forKey: .radarMapEnabled) ?? false
            radarMapConsent = try c.decodeIfPresent(Bool.self, forKey: .radarMapConsent)
            showAverageSpeed = try c.decodeIfPresent(Bool.self, forKey: .showAverageSpeed) ?? true
            cameraSound = try c.decodeIfPresent(Bool.self, forKey: .cameraSound) ?? false
            cameraVoice = try c.decodeIfPresent(Bool.self, forKey: .cameraVoice) ?? false
            cameraDistance = try c.decodeIfPresent(Double.self, forKey: .cameraDistance) ?? 150.0
            // A stored cameraDistance means the user ran a build with the old fixed slider. Keep
            // that deliberate behaviour. A fresh configuration starts in adaptive mode.
            if let mode = try c.decodeIfPresent(CameraWarningMode.self, forKey: .cameraWarningMode) {
                cameraWarningMode = mode
            } else {
                cameraWarningMode = c.contains(.cameraDistance) ? .fixed : .adaptive
            }
            cameraWarningPreference = try c.decodeIfPresent(CameraWarningPreference.self,
                                                            forKey: .cameraWarningPreference) ?? .normal
        }

        var camerasEnabled: Bool {
            fixedCameras || redLightCameras || averageSpeedZones || mobileCameras
        }

        func cameraEnabled(_ kind: SpeedCameraEncounter.Kind) -> Bool {
            switch kind {
            case .fixedSpeed: fixedCameras
            case .redLight: redLightCameras
            case .averageSpeed: averageSpeedZones
            case .mobileEnforcement: mobileCameras
            case .combinedSpeedAndRedLight: fixedCameras || redLightCameras
            }
        }

        /// Speed-aware warning lead. The base is clamped before the preference multiplier; the
        /// final bound is documented and deliberately finite so a fast motorway approach does not
        /// fire absurdly early. A missing speed uses a conservative regional fallback.
        func cameraLeadDistance(speedMetersPerSecond: Double?, kind: SpeedCameraEncounter.Kind) -> Double {
            switch cameraWarningMode {
            case .fixed:
                return min(600, max(75, cameraDistance))
            case .adaptive:
                let fallback = kind == .averageSpeed ? 13.9 : 11.1
                let speed = speedMetersPerSecond.flatMap { $0.isFinite && $0 >= 0 && $0 <= 67 ? $0 : nil } ?? fallback
                var lead = min(600, max(150, speed * 10))
                lead *= cameraWarningPreference.multiplier
                if kind == .averageSpeed { lead *= 1.2 }
                return min(700, max(100, lead))
            }
        }
    }

    private static let roadSetupKey = "navigation.roadSetup.v1"
    private var roadSetupHandled: Bool

    var needsRoadSetup: Bool { !road.enabled && !roadSetupHandled }

    var road: RoadValues {
        didSet {
            if let data = try? JSONEncoder().encode(road) {
                defaults.set(data, forKey: "navigation.roadSettings.v1")
            }
            if road.enabled != oldValue.enabled { markRoadSetupHandled() }
        }
    }

    func completeRoadSetup(enable: Bool) {
        markRoadSetupHandled()
        road.enabled = enable
    }

    private func markRoadSetupHandled() {
        guard !roadSetupHandled else { return }
        roadSetupHandled = true
        defaults.set(true, forKey: Self.roadSetupKey)
    }

    @ObservationIgnored private let defaults: UserDefaults
    var value: Values {
        didSet {
            if let data = try? JSONEncoder().encode(value) {
                defaults.set(data, forKey: "navigation.settings.v1")
            }
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        roadSetupHandled = defaults.bool(forKey: Self.roadSetupKey)
        road = defaults.data(forKey: "navigation.roadSettings.v1")
            .flatMap { try? JSONDecoder().decode(RoadValues.self, from: $0) } ?? RoadValues()
        value = defaults.data(forKey: "navigation.settings.v1")
            .flatMap { try? JSONDecoder().decode(Values.self, from: $0) } ?? Values()
    }

    func speedPresentation(_ metersPerSecond: Double, locale: Locale) -> (amount: String, unit: String) {
        let metric = value.speedUnits == .kilometers ||
            (value.speedUnits == .automatic && locale.measurementSystem != .us && locale.measurementSystem != .uk)
        return NavigationValueFormatter.speed(metersPerSecond, metric: metric, locale: locale)
    }
}
