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
        value = defaults.data(forKey: "navigation.settings.v1")
            .flatMap { try? JSONDecoder().decode(Values.self, from: $0) } ?? Values()
    }

    func speed(_ metersPerSecond: Double, locale: Locale) -> String {
        let metric = value.speedUnits == .kilometers ||
            (value.speedUnits == .automatic && locale.measurementSystem != .us && locale.measurementSystem != .uk)
        let unit: UnitSpeed = metric ? .kilometersPerHour : .milesPerHour
        let formatter = MeasurementFormatter()
        formatter.locale = locale
        formatter.unitOptions = .providedUnit
        formatter.unitStyle = .medium
        formatter.numberFormatter.maximumFractionDigits = 0
        return formatter.string(from: Measurement(value: metersPerSecond, unit: UnitSpeed.metersPerSecond).converted(to: unit))
    }
}
