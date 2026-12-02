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
        var fixedCameras = false
        var redLightCameras = false
        var averageSpeedZones = false
        var cameraVisual = true
        var showCameraMarkers = true
        var showAverageSpeed = true
        var cameraSound = false
        var cameraVoice = false
        var cameraDistance = 150.0

        var camerasEnabled: Bool { fixedCameras || redLightCameras || averageSpeedZones }

        func cameraEnabled(_ kind: SpeedCameraEncounter.Kind) -> Bool {
            switch kind {
            case .fixedSpeed: fixedCameras
            case .redLight: redLightCameras
            case .averageSpeed: averageSpeedZones
            }
        }
    }

    var road: RoadValues {
        didSet {
            if let data = try? JSONEncoder().encode(road) {
                defaults.set(data, forKey: "navigation.roadSettings.v1")
            }
        }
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
        road = defaults.data(forKey: "navigation.roadSettings.v1")
            .flatMap { try? JSONDecoder().decode(RoadValues.self, from: $0) } ?? RoadValues()
        value = defaults.data(forKey: "navigation.settings.v1")
            .flatMap { try? JSONDecoder().decode(Values.self, from: $0) } ?? Values()
    }

    func speedPresentation(_ metersPerSecond: Double, locale: Locale) -> (amount: String, unit: String) {
        let metric = value.speedUnits == .kilometers ||
            (value.speedUnits == .automatic && locale.measurementSystem != .us && locale.measurementSystem != .uk)
        let unit: UnitSpeed = metric ? .kilometersPerHour : .milesPerHour
        let formatter = MeasurementFormatter()
        formatter.locale = locale
        formatter.unitOptions = .providedUnit
        formatter.unitStyle = .short
        formatter.numberFormatter.maximumFractionDigits = 0
        let value = Measurement(value: metersPerSecond, unit: UnitSpeed.metersPerSecond).converted(to: unit).value
        return (formatter.numberFormatter.string(from: NSNumber(value: value)) ?? "–", formatter.string(from: unit))
    }
}
