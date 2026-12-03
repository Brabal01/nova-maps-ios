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
        var showLaneGuidance = true
        var showTrafficSignals = true
        var showStopSigns = true
        var showRailwayCrossings = true
        var fixedCameras = false
        var redLightCameras = false
        var averageSpeedZones = false
        var cameraVisual = true
        var showCameraMarkers = true
        var showAverageSpeed = true
        var cameraSound = false
        var cameraVoice = false
        var cameraDistance = 150.0

        init() {}

        private enum CodingKeys: String, CodingKey {
            case enabled, showLimit, warnOverspeed, tolerance, speakOverspeed, soundOverspeed
            case upcomingLimit, showRoadName, showStructures, showToll
            case showLaneGuidance, showTrafficSignals, showStopSigns, showRailwayCrossings
            case fixedCameras, redLightCameras, averageSpeedZones, cameraVisual
            case showCameraMarkers, showAverageSpeed, cameraSound, cameraVoice, cameraDistance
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
            showLaneGuidance = try c.decodeIfPresent(Bool.self, forKey: .showLaneGuidance) ?? true
            showTrafficSignals = try c.decodeIfPresent(Bool.self, forKey: .showTrafficSignals) ?? true
            showStopSigns = try c.decodeIfPresent(Bool.self, forKey: .showStopSigns) ?? true
            showRailwayCrossings = try c.decodeIfPresent(Bool.self, forKey: .showRailwayCrossings) ?? true
            fixedCameras = try c.decodeIfPresent(Bool.self, forKey: .fixedCameras) ?? false
            redLightCameras = try c.decodeIfPresent(Bool.self, forKey: .redLightCameras) ?? false
            averageSpeedZones = try c.decodeIfPresent(Bool.self, forKey: .averageSpeedZones) ?? false
            cameraVisual = try c.decodeIfPresent(Bool.self, forKey: .cameraVisual) ?? true
            showCameraMarkers = try c.decodeIfPresent(Bool.self, forKey: .showCameraMarkers) ?? true
            showAverageSpeed = try c.decodeIfPresent(Bool.self, forKey: .showAverageSpeed) ?? true
            cameraSound = try c.decodeIfPresent(Bool.self, forKey: .cameraSound) ?? false
            cameraVoice = try c.decodeIfPresent(Bool.self, forKey: .cameraVoice) ?? false
            cameraDistance = try c.decodeIfPresent(Double.self, forKey: .cameraDistance) ?? 150.0
        }

        var camerasEnabled: Bool { fixedCameras || redLightCameras || averageSpeedZones }

        func cameraEnabled(_ kind: SpeedCameraEncounter.Kind) -> Bool {
            switch kind {
            case .fixedSpeed: fixedCameras
            case .redLight: redLightCameras
            case .averageSpeed: averageSpeedZones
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
