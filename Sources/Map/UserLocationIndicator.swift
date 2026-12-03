import CoreLocation
import MapKit
import UIKit

/// Pure deterministic math helpers for the Apple-Maps-style user location indicator and heading cone.
enum UserLocationConeMath {
    static let dotDiameter: CGFloat = 22.0
    static let coneSpreadDegrees: Double = 62.0

    /// Returns the screen-space rotation angle (in degrees, clockwise from up) for the heading cone,
    /// accounting for current map rotation so North Up rotates the cone freely and Heading Up avoids double rotation.
    static func relativeConeAngle(deviceHeading: Double, mapHeading: Double) -> Double {
        NavigationMath.delta(mapHeading, deviceHeading)
    }

    /// Computes the horizontal GPS accuracy ring radius in screen points from actual `horizontalAccuracy`.
    /// Returns `nil` when accuracy is invalid or smaller than the blue dot itself (never fabricates a fixed ring).
    static func accuracyRadiusPoints(
        horizontalAccuracyMeters: Double,
        metersPerPoint: Double,
        dotRadius: CGFloat = dotDiameter * 0.5,
        maxRadiusPoints: CGFloat = 140
    ) -> CGFloat? {
        guard horizontalAccuracyMeters.isFinite, horizontalAccuracyMeters > 0,
              metersPerPoint.isFinite, metersPerPoint > 0 else { return nil }
        let rawRadius = CGFloat(horizontalAccuracyMeters / metersPerPoint)
        guard rawRadius > dotRadius + 3 else { return nil }
        return min(maxRadiusPoints, rawRadius)
    }

    /// Returns target cone opacity for the current heading quality and GPS freshness.
    static func coneOpacity(quality: HeadingQuality, isLocationStale: Bool) -> CGFloat {
        guard !isLocationStale else { return 0 }
        switch quality {
        case .reliable: return 0.92
        case .lowConfidence: return 0.38
        case .unavailable: return 0
        }
    }
}

/// Apple-Maps-style user location indicator shown outside active navigation (Browse & Route Planning):
/// - Crisp blue circular dot (`#007AFF`) with bright white contrast border and soft shadow
/// - Translucent radial-gradient blue heading cone emanating from dot center (works while stationary!)
/// - Real GPS horizontal-accuracy halo dynamically scaled to current map zoom
final class UserLocationConeAnnotationView: MKAnnotationView {
    static let reuseIdentifier = "NovaUserLocationCone"

    private let accuracyLayer = CAShapeLayer()
    private let coneView = HeadingConeWedgeView(frame: CGRect(x: 0, y: 0, width: 108, height: 108))
    private let dotContainer = UIView(frame: CGRect(x: 0, y: 0, width: 22, height: 22))
    private let blueCore = UIView(frame: CGRect(x: 3, y: 3, width: 16, height: 16))
    private var lastConeAngle: Double?
    private var lastLocationTimestamp: Date?
    private var isLocationStale = false

    override init(annotation: (any MKAnnotation)?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        setup()
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        frame = CGRect(x: 0, y: 0, width: 108, height: 108)
        centerOffset = .zero
        canShowCallout = false
        displayPriority = .required
        zPriority = .max
        isUserInteractionEnabled = false

        let centerPoint = CGPoint(x: bounds.midX, y: bounds.midY)

        // 1. Real GPS accuracy halo (hidden until valid horizontalAccuracy > dot radius)
        accuracyLayer.fillColor = UIColor(red: 0.0, green: 0.478, blue: 1.0, alpha: 0.14).cgColor
        accuracyLayer.strokeColor = UIColor(red: 0.0, green: 0.478, blue: 1.0, alpha: 0.28).cgColor
        accuracyLayer.lineWidth = 1.0
        accuracyLayer.isHidden = true
        layer.addSublayer(accuracyLayer)

        // 2. Translucent blue directional heading cone emanating from dot center
        coneView.center = centerPoint
        coneView.alpha = 0
        coneView.isUserInteractionEnabled = false
        addSubview(coneView)

        // 3. Apple Maps-style white-bordered blue dot with subtle shadow
        dotContainer.center = centerPoint
        dotContainer.backgroundColor = .white
        dotContainer.layer.cornerRadius = 11
        dotContainer.layer.shadowColor = UIColor.black.cgColor
        dotContainer.layer.shadowOpacity = 0.26
        dotContainer.layer.shadowRadius = 4
        dotContainer.layer.shadowOffset = CGSize(width: 0, height: 1.5)

        blueCore.backgroundColor = UIColor(red: 0.0, green: 0.478, blue: 1.0, alpha: 1.0) // #007AFF
        blueCore.layer.cornerRadius = 8
        dotContainer.addSubview(blueCore)
        addSubview(dotContainer)

        isAccessibilityElement = true
        accessibilityLabel = String(localized: "Current location")
        accessibilityIdentifier = "userLocationBlueDot"
    }

    func updateHeading(_ reading: HeadingReading?, mapHeading: Double, now: Date = Date()) {
        guard let reading, !reading.isStale(at: now), !isLocationStale else {
            if coneView.alpha > 0.01 {
                UIView.animate(withDuration: 0.22) { self.coneView.alpha = 0 }
            }
            return
        }

        let targetAlpha = UserLocationConeMath.coneOpacity(quality: reading.quality, isLocationStale: isLocationStale)
        let relative = UserLocationConeMath.relativeConeAngle(deviceHeading: reading.degrees, mapHeading: mapHeading)
        let radians = CGFloat(relative * .pi / 180.0)

        let shouldAnimate = !UIAccessibility.isReduceMotionEnabled && lastConeAngle != nil
        lastConeAngle = relative
        if shouldAnimate {
            UIView.animate(withDuration: 0.14, delay: 0, options: [.beginFromCurrentState, .curveEaseOut, .allowUserInteraction]) {
                self.coneView.transform = CGAffineTransform(rotationAngle: radians)
                self.coneView.alpha = targetAlpha
            }
        } else {
            coneView.transform = CGAffineTransform(rotationAngle: radians)
            coneView.alpha = targetAlpha
        }
    }

    func updateLocation(_ location: CLLocation?, mapView: MKMapView, now: Date = Date()) {
        guard let location, location.horizontalAccuracy >= 0 else {
            setStale(true)
            accuracyLayer.isHidden = true
            return
        }
        lastLocationTimestamp = location.timestamp
        let age = abs(now.timeIntervalSince(location.timestamp))
        let stale = age > 20 || location.horizontalAccuracy > 150
        setStale(stale)

        guard !stale, mapView.bounds.width > 20 else {
            accuracyLayer.isHidden = true
            return
        }
        let metersPerPoint = MKMetersPerMapPointAtLatitude(location.coordinate.latitude) *
            (mapView.visibleMapRect.size.width / Double(mapView.bounds.width))
        if let radius = UserLocationConeMath.accuracyRadiusPoints(
            horizontalAccuracyMeters: location.horizontalAccuracy,
            metersPerPoint: metersPerPoint
        ) {
            let rect = CGRect(
                x: bounds.midX - radius,
                y: bounds.midY - radius,
                width: radius * 2,
                height: radius * 2
            )
            accuracyLayer.path = UIBezierPath(ovalIn: rect).cgPath
            accuracyLayer.isHidden = false
        } else {
            accuracyLayer.isHidden = true
        }
    }

    private func setStale(_ stale: Bool) {
        isLocationStale = stale
        dotContainer.alpha = stale ? 0.45 : 1.0
        blueCore.backgroundColor = stale
            ? UIColor.systemGray
            : UIColor(red: 0.0, green: 0.478, blue: 1.0, alpha: 1.0)
        if stale && coneView.alpha > 0.01 {
            coneView.alpha = 0
        }
    }
}

/// Custom CoreGraphics radial-gradient blue wedge pointing upward (0° = up) so `CGAffineTransform` rotates it smoothly.
private final class HeadingConeWedgeView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) * 0.5
        let halfSpread = CGFloat((UserLocationConeMath.coneSpreadDegrees * 0.5) * .pi / 180.0)
        let startAngle = -CGFloat.pi / 2 - halfSpread
        let endAngle = -CGFloat.pi / 2 + halfSpread

        context.saveGState()
        let wedge = UIBezierPath()
        wedge.move(to: center)
        wedge.addArc(withCenter: center, radius: radius, startAngle: startAngle, endAngle: endAngle, clockwise: true)
        wedge.close()
        wedge.addClip()

        let colors = [
            UIColor(red: 0.0, green: 0.478, blue: 1.0, alpha: 0.46).cgColor,
            UIColor(red: 0.0, green: 0.478, blue: 1.0, alpha: 0.20).cgColor,
            UIColor(red: 0.0, green: 0.478, blue: 1.0, alpha: 0.0).cgColor
        ] as CFArray
        let locations: [CGFloat] = [0.0, 0.55, 1.0]
        if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locations) {
            context.drawRadialGradient(
                gradient,
                startCenter: center,
                startRadius: 4,
                endCenter: center,
                endRadius: radius,
                options: [.drawsAfterEndLocation]
            )
        }
        context.restoreGState()
    }
}
