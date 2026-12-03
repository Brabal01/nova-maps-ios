import MapKit
import UIKit

enum MapCameraState: String, Equatable, Sendable {
    case freeBrowsing, followUser, followRoute, routeOverview, manualExploration
}

/// Pure, deterministic camera look-ahead & adaptive zoom calculations for Navigation Camera 2.0.
enum NavigationCameraMath {
    /// Target vertical arrow position as a fraction of the usable map height from the top edge (70–80% band).
    static let defaultArrowFraction: Double = 0.76

    static func adaptiveDistance(
        mode: RouteMode,
        speed: Double?,
        maneuverDistance: Double?,
        maneuverKind: NavigationManeuver.Kind?,
        autoZoom: Bool
    ) -> Double {
        guard autoZoom else {
            switch mode {
            case .walking: return 300
            case .cycling: return 440
            case .driving: return 740
            case .transit: return 950
            }
        }
        let v = max(0, speed ?? 0)
        let base: Double
        switch mode {
        case .walking:
            base = 250 + v * 14
        case .cycling:
            base = 340 + v * 22
        case .driving:
            if v >= 24.0 {
                // Highway regime (~86+ km/h): long forward preview
                base = 1_120 + (v - 24.0) * 52
            } else if v >= 14.0 {
                // Arterial / suburban (~50–86 km/h)
                base = 640 + (v - 14.0) * 48
            } else {
                // Urban (< 50 km/h)
                base = 420 + v * 16
            }
        case .transit:
            base = 700 + v * 25
        }

        let cap: Double = mode == .driving ? 2_000 : 1_200
        let clampedBase = min(cap, base)

        guard let maneuverDistance, maneuverDistance >= 0 else { return clampedBase }
        let approachWindow: Double = switch maneuverKind {
        case .roundabout, .sharpLeft, .sharpRight, .uTurn: 380
        case .exit, .rampOn, .fork, .merge: 450
        default: 340
        }
        guard maneuverDistance < approachWindow else { return clampedBase }

        let close: Double
        switch mode {
        case .walking:
            close = 200
        case .cycling:
            close = 250
        case .driving:
            let complexityTightening: Double = switch maneuverKind {
            case .roundabout, .sharpLeft, .sharpRight, .uTurn: 0.85
            default: 1.0
            }
            close = (310 + min(v, 18) * 10) * complexityTightening
        case .transit:
            close = 480
        }
        let ratio = min(1, max(0, maneuverDistance / approachWindow))
        // Smooth ease-out curve avoids abrupt zoom jumps approaching junctions
        let eased = ratio * ratio * (3 - 2 * ratio)
        return min(cap, close + (clampedBase - close) * eased)
    }

    /// Computes forward look-ahead distance (in meters ahead of the vehicle) so the navigation arrow
    /// sits in the 70–80% band of the usable map area (between topOverlayInset and bottomOverlayInset).
    static func forwardLookAheadMeters(
        distance: Double,
        pitchDegrees: Double,
        viewportHeight: CGFloat,
        topInset: CGFloat,
        bottomInset: CGFloat,
        targetArrowFraction: Double = defaultArrowFraction
    ) -> Double {
        let totalH = max(Double(viewportHeight), 280.0)
        let safeTop = max(0, min(Double(topInset), totalH * 0.45))
        let safeBottom = max(0, min(Double(bottomInset), totalH * 0.40))
        let usableH = max(120.0, totalH - safeTop - safeBottom)

        let clampedFraction = min(0.80, max(0.70, targetArrowFraction))
        let targetArrowY = safeTop + usableH * clampedFraction
        let screenCenterY = totalH * 0.5
        let shiftBelowCenter = max(0.06 * totalH, targetArrowY - screenCenterY)
        let shiftRatio = shiftBelowCenter / totalH

        // MapKit camera vertical span at pitch=0 is ~0.536 * cameraDistance (30° vertical FOV).
        // Under 3D pitch, perspective foreshortens the lower viewport, requiring additional forward shift.
        let verticalSpanMeters = distance * 0.536
        let pitchFactor = 1.0 + (max(0, min(65, pitchDegrees)) / 90.0) * 0.62
        let rawAhead = verticalSpanMeters * shiftRatio * pitchFactor

        // Guarantee strong forward look-ahead without pushing the arrow off the bottom edge.
        let minAhead = distance * (pitchDegrees > 5 ? 0.22 : 0.16)
        let maxAhead = distance * (pitchDegrees > 5 ? 0.44 : 0.34)
        return min(maxAhead, max(minAhead, rawAhead))
    }
}

struct NavigationCameraFrame: Equatable {
    let point: GeoPoint
    let heading: Double
    let speed: Double?
    let maneuverDistance: Double?
    let walking: Bool
    let follows: Bool
    let pitch: Bool
    let autoZoom: Bool
    let fresh: Bool
    let renderMotion: Bool
    var mode: RouteMode = .driving
    var topOverlayInset: CGFloat = 0
    var bottomOverlayInset: CGFloat = 0
    var upcomingManeuverKind: NavigationManeuver.Kind? = nil
    var isStationary: Bool = false
    var gpsSignalLost: Bool = false

    var targetDistance: Double {
        let activeMode = walking ? .walking : mode
        return NavigationCameraMath.adaptiveDistance(
            mode: activeMode,
            speed: speed,
            maneuverDistance: maneuverDistance,
            maneuverKind: upcomingManeuverKind,
            autoZoom: autoZoom
        )
    }

    var visualPoint: GeoPoint {
        guard renderMotion, fresh, !isStationary, !gpsSignalLost, let speed, speed >= 1.1 else { return point }
        return Self.ahead(of: point, heading: heading, meters: min(8, speed * 0.28))
    }

    static func ahead(of point: GeoPoint, heading: Double, meters: Double) -> GeoPoint {
        let radians = heading * .pi / 180
        let longitudeFactor = max(0.01, cos(point.latitude * .pi / 180))
        let latitude = point.latitude + cos(radians) * meters / 111_195
        let longitude = NavigationMath.delta(0, point.longitude + sin(radians) * meters / (111_195 * longitudeFactor))
        return GeoPoint(latitude: latitude, longitude: longitude) ?? point
    }
}

final class NavigationMapPin: NSObject, MKAnnotation {
    @objc dynamic var coordinate: CLLocationCoordinate2D
    var bearing: Double

    init(_ frame: NavigationCameraFrame) {
        coordinate = frame.visualPoint.coordinate
        bearing = frame.heading
        super.init()
    }
}

final class NavigationMapPinView: MKAnnotationView {
    private let glyph = UIImageView(image: UIImage(systemName: "location.north.fill"))

    override init(annotation: (any MKAnnotation)?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        frame = CGRect(x: 0, y: 0, width: 40, height: 40)
        displayPriority = .required
        collisionMode = .circle
        canShowCallout = false
        glyph.frame = CGRect(x: 4, y: 3, width: 32, height: 32)
        glyph.contentMode = .scaleAspectFit
        glyph.tintColor = .white
        backgroundColor = .systemBlue
        layer.cornerRadius = 20
        layer.shadowRadius = 5
        layer.shadowOpacity = 0.38
        layer.shadowOffset = .zero
        layer.borderColor = UIColor.white.cgColor
        layer.borderWidth = 2
        addSubview(glyph)
        isAccessibilityElement = true
        accessibilityLabel = String(localized: "Navigation position")
    }

    required init?(coder: NSCoder) { return nil }

    func rotate(relativeHeading: Double) {
        glyph.transform = CGAffineTransform(rotationAngle: relativeHeading * .pi / 180)
    }
}

@MainActor
final class NavigationCameraController {
    private var pin: NavigationMapPin?
    private var lastFrame: NavigationCameraFrame?
    private var lastDistance: Double?
    private var lastReliableHeading: Double?

    func update(on map: MKMapView, frame: NavigationCameraFrame?) {
        guard let frame else {
            if let pin { map.removeAnnotation(pin) }
            pin = nil
            lastFrame = nil
            lastDistance = nil
            lastReliableHeading = nil
            return
        }
        guard frame != lastFrame else { return }
        let previous = lastFrame
        lastFrame = frame

        // Hold last reliable heading while stationary so GPS drift never rotates the map.
        let effectiveHeading: Double
        if frame.isStationary, let held = lastReliableHeading {
            effectiveHeading = held
        } else {
            effectiveHeading = frame.heading
            if frame.fresh && !frame.gpsSignalLost {
                lastReliableHeading = frame.heading
            }
        }

        let animated = frame.renderMotion && !UIAccessibility.isReduceMotionEnabled
        if let pin {
            pin.bearing = effectiveHeading
            if animated {
                UIView.animate(withDuration: 0.34, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
                    pin.coordinate = frame.visualPoint.coordinate
                    self.rotate(on: map)
                }
            } else {
                pin.coordinate = frame.visualPoint.coordinate
                rotate(on: map)
            }
        } else {
            let newPin = NavigationMapPin(frame)
            newPin.bearing = effectiveHeading
            pin = newPin
            map.addAnnotation(newPin)
        }

        // On GPS loss or manual exploration, hold camera safely without fabricating movement.
        guard frame.follows, frame.fresh, !frame.gpsSignalLost else { return }

        let target = frame.targetDistance
        let distance: Double
        if let lastDistance, previous?.pitch == frame.pitch {
            let deadband: Double = frame.walking ? 20 : 48
            distance = abs(lastDistance - target) < deadband ? lastDistance
                : lastDistance + (target - lastDistance) * 0.32
        } else {
            distance = target
        }
        lastDistance = distance

        let pitchDegrees: Double = frame.pitch ? (frame.walking ? 44 : 52) : 0
        let aheadMeters = NavigationCameraMath.forwardLookAheadMeters(
            distance: distance,
            pitchDegrees: pitchDegrees,
            viewportHeight: map.bounds.height,
            topInset: frame.topOverlayInset,
            bottomInset: frame.bottomOverlayInset
        )
        let center = NavigationCameraFrame.ahead(of: frame.point, heading: effectiveHeading, meters: aheadMeters)
        let camera = MKMapCamera(
            lookingAtCenter: center.coordinate,
            fromDistance: distance,
            pitch: pitchDegrees,
            heading: effectiveHeading
        )
        map.setCamera(camera, animated: animated)
    }

    func rotate(on map: MKMapView) {
        guard let pin, let view = map.view(for: pin) as? NavigationMapPinView else { return }
        let isValid = lastFrame?.fresh == true && lastFrame?.gpsSignalLost != true
        view.alpha = isValid ? 1 : 0.45
        view.rotate(relativeHeading: NavigationMath.delta(map.camera.heading, pin.bearing))
    }
}
