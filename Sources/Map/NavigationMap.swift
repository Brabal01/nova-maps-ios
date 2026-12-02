import MapKit
import UIKit

enum MapCameraState: String, Equatable, Sendable {
    case freeBrowsing, followUser, followRoute, routeOverview, manualExploration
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

    var targetDistance: Double {
        let activeMode = walking ? .walking : mode
        guard autoZoom else {
            switch activeMode {
            case .walking: return 320
            case .cycling: return 460
            case .driving: return 760
            case .transit: return 950
            }
        }
        let speed = max(0, self.speed ?? 0)
        let base: Double
        switch activeMode {
        case .walking: base = 260 + speed * 14
        case .cycling: base = 340 + speed * 22
        case .driving: base = 440 + speed * 34
        case .transit: base = 700 + speed * 25
        }
        let cap: Double = activeMode == .driving ? 1_900 : 1_200
        guard let maneuverDistance, maneuverDistance < 360 else { return min(cap, base) }
        let close = activeMode == .walking ? 210 : (activeMode == .cycling ? 260 : 320 + speed * 12)
        let ratio = min(1, max(0, maneuverDistance / 360))
        return min(cap, close + (base - close) * ratio)
    }

    var visualPoint: GeoPoint {
        guard renderMotion, fresh, let speed, speed >= 1.1 else { return point }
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

    func update(on map: MKMapView, frame: NavigationCameraFrame?) {
        guard let frame else {
            if let pin { map.removeAnnotation(pin) }
            pin = nil
            lastFrame = nil
            lastDistance = nil
            return
        }
        guard frame != lastFrame else { return }
        let previous = lastFrame
        lastFrame = frame
        let animated = frame.renderMotion && !UIAccessibility.isReduceMotionEnabled
        if let pin {
            pin.bearing = frame.heading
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
            pin = newPin
            map.addAnnotation(newPin)
        }
        guard frame.follows, frame.fresh else { return }

        let target = frame.targetDistance
        let distance: Double
        if let lastDistance, previous?.pitch == frame.pitch {
            distance = abs(lastDistance - target) < (frame.walking ? 20 : 54) ? lastDistance
                : lastDistance + (target - lastDistance) * 0.37
        } else {
            distance = target
        }
        lastDistance = distance
        let aspect = map.bounds.width > 0 ? map.bounds.height / map.bounds.width : 1
        let verticalRoom = min(1, max(0.35, aspect))
        let center = NavigationCameraFrame.ahead(of: frame.point, heading: frame.heading,
                                                 meters: distance * verticalRoom * (frame.pitch ? 0.11 : 0.15))
        let camera = MKMapCamera(lookingAtCenter: center.coordinate, fromDistance: distance,
                                 pitch: frame.pitch ? (frame.walking ? 44 : 53) : 0, heading: frame.heading)
        map.setCamera(camera, animated: animated)
    }

    func rotate(on map: MKMapView) {
        guard let pin, let view = map.view(for: pin) as? NavigationMapPinView else { return }
        view.alpha = lastFrame?.fresh == true ? 1 : 0.55
        view.rotate(relativeHeading: NavigationMath.delta(map.camera.heading, pin.bearing))
    }
}
