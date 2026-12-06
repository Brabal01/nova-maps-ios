import MapKit
import UIKit

enum MapCameraState: String, Equatable, Sendable {
    case following
    case freeExploration
    case recentering
    case routeOverview
    case maneuverPreview
    /// Maneuver preview remains selected, but the camera belongs to the user. GPS, traffic,
    /// metadata and ordinary SwiftUI updates must not write the camera while this state is active.
    case maneuverPreviewManual
}

struct ManeuverPreviewCameraTarget: Equatable, Sendable {
    let maneuverID: UUID
    let focusPoint: GeoPoint
    let approachBearing: Double?
    let framingPoints: [GeoPoint]
}

/// Distinguishes a deliberate automatic re-framing from the preserved manual preview scale.
enum ManeuverPreviewScalePolicy: String, Equatable, Sendable {
    case defaultFraming
    case preserveManual
}

/// Transition budget for a preview camera change. Widely separated maneuvers do not fly across
/// the whole map, and Reduce Motion always repositions without animation.
enum ManeuverPreviewTransition: Equatable, Sendable {
    case animated(TimeInterval)
    case immediate

    static let nearbyDuration: TimeInterval = 0.26
    static let immediateDistanceMeters: Double = 2_500

    static func resolve(distanceMeters: Double, reduceMotion: Bool) -> Self {
        guard !reduceMotion, distanceMeters.isFinite, distanceMeters <= immediateDistanceMeters else {
            return .immediate
        }
        return .animated(nearbyDuration)
    }
}

/// Keeps a user-selected preview zoom factor across ordinary maneuver swipes.
///
/// The factor is relative to the automatic preview distance of the junction that was on screen
/// when the user finished adjusting the camera. It is clamped to a readable range and never
/// replaces a user scale merely because the gesture ended.
struct ManeuverPreviewScaleState: Equatable, Sendable {
    static let minimumFactor: Double = 0.40
    static let maximumFactor: Double = 2.50

    private(set) var factor: Double = 1

    var isManualScale: Bool { abs(factor - 1) > 0.001 }

    mutating func reset() {
        factor = 1
    }

    /// Captures `currentDistance / baseDistance`, where `baseDistance` is the automatic preview
    /// distance that was applied before the user adjusted the camera.
    mutating func preserve(currentDistance: Double?, baseDistance: Double?) {
        guard let currentDistance, let baseDistance,
              currentDistance.isFinite, baseDistance.isFinite,
              currentDistance > 0, baseDistance > 0 else { return }
        factor = min(Self.maximumFactor, max(Self.minimumFactor, currentDistance / baseDistance))
    }

    /// Applies the preserved factor while keeping the junction and its approach/exit legs usable.
    func distance(defaultDistance: Double, framingRadius: Double, mode: RouteMode) -> Double {
        let base = defaultDistance.isFinite && defaultDistance > 0 ? defaultDistance : 340
        let radius = framingRadius.isFinite && framingRadius > 0 ? framingRadius : 0
        let minimumReadable = max(mode == .walking ? 180 : 250, radius * 1.9)
        let maximumReadable = max(
            base * 1.05,
            min(mode == .walking ? 1_400 : 2_600, max(base * 2.6, radius * 5.0))
        )
        let requested = base * min(Self.maximumFactor, max(Self.minimumFactor, factor))
        return min(maximumReadable, max(minimumReadable, requested))
    }
}

struct NavigationCameraMetrics: Equatable, Sendable {
    var recenterAnimationsStarted: Int = 0
    var coalescedUpdatesDuringRecenter: Int = 0
    var skippedRedundantCameraUpdates: Int = 0
    var manualInterruptions: Int = 0
    var maneuverPreviewTransitions: Int = 0
    var steadyFollowUpdatesApplied: Int = 0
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
        autoZoom: Bool,
        followingManeuverKind: NavigationManeuver.Kind? = nil,
        followingManeuverDistance: Double? = nil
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
        let followingSoon = (followingManeuverDistance ?? .infinity) <= 140 &&
            (followingManeuverKind?.isTurn == true)
        let approachWindow: Double = switch maneuverKind {
        case .roundabout, .sharpLeft, .sharpRight, .uTurn: 380
        case .exit, .rampStraight, .rampOn, .fork, .merge: 450
        default: followingSoon ? 440 : 340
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
            case .exit, .rampStraight, .rampOn, .fork, .merge: 0.92
            default: 1.0
            }
            let consecutiveBoost = followingSoon ? 1.06 : 1.0
            close = (310 + min(v, 18) * 10) * complexityTightening * consecutiveBoost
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

    /// Computes camera distance suitable for framing a previewed maneuver junction and its approach/exit legs.
    static func previewDistance(for target: ManeuverPreviewCameraTarget, mode: RouteMode) -> Double {
        let minDistance: Double = mode == .walking ? 240 : 340
        let maxDistance: Double = mode == .walking ? 520 : 900
        guard target.framingPoints.count >= 2 else { return minDistance }
        let maxRadius = target.framingPoints.map { target.focusPoint.distance(to: $0) }.max() ?? 0
        return min(maxDistance, max(minDistance, maxRadius * 3.1))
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
    var followingManeuverKind: NavigationManeuver.Kind? = nil
    var followingManeuverDistance: Double? = nil
    var isStationary: Bool = false
    var gpsSignalLost: Bool = false
    var cameraState: MapCameraState = .following
    var recenterNonce: UUID? = nil
    var orientationMode: MapOrientationMode = .courseUp
    var deviceHeading: Double? = nil
    var maneuverPreview: ManeuverPreviewCameraTarget? = nil
    var maneuverPreviewScale: ManeuverPreviewScalePolicy = .defaultFraming
    /// Monotonic preview request identity. A lower value is stale and must never overwrite a
    /// newer selected maneuver.
    var maneuverPreviewGeneration: Int? = nil

    var targetDistance: Double {
        let activeMode = walking ? .walking : mode
        let base = NavigationCameraMath.adaptiveDistance(
            mode: activeMode,
            speed: speed,
            maneuverDistance: maneuverDistance,
            maneuverKind: upcomingManeuverKind,
            autoZoom: autoZoom,
            followingManeuverKind: followingManeuverKind,
            followingManeuverDistance: followingManeuverDistance
        )
        // A tall lane/signboard HUD reduces the usable map area. A small bounded widening keeps
        // the junction and its approach inside the unobstructed viewport without fighting the
        // existing top/bottom insets.
        let hudBoost = min(1.12, max(1.0, 1.0 + max(0, Double(topOverlayInset) - 120) / 900))
        return base * hudBoost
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
    var isWalking: Bool

    init(_ frame: NavigationCameraFrame) {
        coordinate = frame.visualPoint.coordinate
        bearing = frame.heading
        isWalking = frame.walking
        super.init()
    }
}

final class NavigationMapPinView: MKAnnotationView {
    static let directionalSymbolName = "location.north.fill"

    private let halo = UIView()
    private let badge = UIView()
    private let glyph = UIImageView(image: UIImage(systemName: NavigationMapPinView.directionalSymbolName))
    private var currentWalking = false
    private(set) var appliedSymbolName = NavigationMapPinView.directionalSymbolName
    private(set) var appliedRelativeHeading: Double = 0

    var glyphTransform: CGAffineTransform { glyph.transform }

    override init(annotation: (any MKAnnotation)?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        frame = CGRect(x: 0, y: 0, width: 58, height: 58)
        displayPriority = .required
        collisionMode = .circle
        canShowCallout = false
        backgroundColor = .clear

        halo.frame = bounds
        halo.layer.cornerRadius = 29
        halo.backgroundColor = UIColor(red: 0.14, green: 0.62, blue: 1.0, alpha: 0.24)
        addSubview(halo)

        badge.frame = CGRect(x: 9, y: 9, width: 40, height: 40)
        badge.layer.cornerRadius = 20
        badge.backgroundColor = UIColor(red: 0.024, green: 0.282, blue: 0.965, alpha: 1.0)
        badge.layer.borderColor = UIColor.white.cgColor
        badge.layer.borderWidth = 3
        badge.layer.shadowRadius = 6
        badge.layer.shadowOpacity = 0.34
        badge.layer.shadowOffset = .zero
        addSubview(badge)

        glyph.frame = CGRect(x: 8, y: 7, width: 24, height: 24)
        glyph.contentMode = .scaleAspectFit
        glyph.tintColor = .white
        badge.addSubview(glyph)

        isAccessibilityElement = true
        accessibilityLabel = String(localized: "Navigation position")
        if let pin = annotation as? NavigationMapPin {
            configure(walking: pin.isWalking)
        }
    }

    required init?(coder: NSCoder) { return nil }

    func configure(walking: Bool) {
        guard currentWalking != walking else { return }
        currentWalking = walking
        // Standard directional navigation arrow for both driving and active walking/transit-walking.
        appliedSymbolName = Self.directionalSymbolName
        glyph.image = UIImage(systemName: Self.directionalSymbolName)
        glyph.tintColor = .white
        badge.backgroundColor = walking
            ? UIColor(red: 0.024, green: 0.365, blue: 0.980, alpha: 1.0)
            : UIColor(red: 0.024, green: 0.282, blue: 0.965, alpha: 1.0)
        badge.layer.borderColor = UIColor.white.cgColor
        halo.backgroundColor = walking
            ? UIColor(red: 0.141, green: 0.847, blue: 0.980, alpha: 0.28)
            : UIColor(red: 0.14, green: 0.62, blue: 1.0, alpha: 0.24)
    }

    func rotate(relativeHeading: Double) {
        if let pin = annotation as? NavigationMapPin {
            configure(walking: pin.isWalking)
        }
        let safeHeading = relativeHeading.isFinite ? relativeHeading : 0
        appliedRelativeHeading = safeHeading
        glyph.transform = CGAffineTransform(rotationAngle: safeHeading * .pi / 180)
    }
}

@MainActor
final class NavigationCameraController {
    private struct AppliedCamera {
        let center: GeoPoint
        let distance: Double
        let pitch: Double
        let heading: Double
    }

    static let recenterDuration: TimeInterval = 0.38

    private var pin: NavigationMapPin?
    private var lastFrame: NavigationCameraFrame?
    private var lastDistance: Double?
    private var lastReliableHeading: Double?
    private var lastAppliedCamera: AppliedCamera?
    private var lastRecenterNonce: UUID?
    private var lastPreviewManeuverID: UUID?
    private var lastPreviewGeneration: Int?
    private var manualPreviewGeneration: Int?
    private var lastPreviewDistance: Double?
    private var lastPreviewTarget: ManeuverPreviewCameraTarget?
    private var previewScale = ManeuverPreviewScaleState()
    private var pendingFollowFrame: NavigationCameraFrame?
    private var recenterTask: Task<Void, Never>?

    private(set) var state: MapCameraState = .following
    private(set) var metrics = NavigationCameraMetrics()
    var onRecenterCompleted: (() -> Void)?

    func reset() {
        recenterTask?.cancel()
        recenterTask = nil
        pendingFollowFrame = nil
        lastFrame = nil
        lastDistance = nil
        lastReliableHeading = nil
        lastAppliedCamera = nil
        lastRecenterNonce = nil
        lastPreviewManeuverID = nil
        lastPreviewGeneration = nil
        manualPreviewGeneration = nil
        lastPreviewDistance = nil
        lastPreviewTarget = nil
        previewScale.reset()
        state = .following
    }

    func interruptForManualGesture() {
        if state == .recentering {
            recenterTask?.cancel()
            recenterTask = nil
            pendingFollowFrame = nil
        }
        lastPreviewManeuverID = nil
        state = .freeExploration
        metrics.manualInterruptions += 1
    }

    /// Geometric camera distance derived from MapKit altitude and pitch. Used only to preserve a
    /// user-selected preview scale; no camera mutation depends on this approximation.
    nonisolated static func cameraDistance(altitude: Double, pitch: Double) -> Double? {
        guard altitude.isFinite, altitude > 0, pitch.isFinite else { return nil }
        let radians = pitch * .pi / 180
        return altitude / max(0.35, cos(radians))
    }

    func update(on map: MKMapView, frame: NavigationCameraFrame?) {
        guard let frame else {
            if let pin { map.removeAnnotation(pin) }
            pin = nil
            reset()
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
        let pinBearing = Self.resolvedPinBearing(
            walking: frame.walking,
            isStationary: frame.isStationary,
            travelHeading: effectiveHeading,
            deviceHeading: frame.deviceHeading,
            lastReliableHeading: lastReliableHeading
        )

        let animated = frame.renderMotion && !UIAccessibility.isReduceMotionEnabled
        updatePin(on: map, frame: frame, pinBearing: pinBearing, animated: animated)

        // Route overview, free exploration and manual preview: never override the user's camera
        // with GPS or unrelated state updates.
        if frame.cameraState == .freeExploration ||
            frame.cameraState == .routeOverview ||
            frame.cameraState == .maneuverPreviewManual {
            if state == .recentering {
                recenterTask?.cancel()
                recenterTask = nil
                pendingFollowFrame = nil
            }
            lastPreviewManeuverID = nil
            if frame.cameraState == .maneuverPreviewManual {
                manualPreviewGeneration = frame.maneuverPreviewGeneration
            }
            state = frame.cameraState
            return
        }

        // Maneuver preview: frame the selected maneuver junction with one deterministic
        // transition. A new generation supersedes any older preview request.
        if frame.cameraState == .maneuverPreview, let target = frame.maneuverPreview {
            if state == .recentering {
                recenterTask?.cancel()
                recenterTask = nil
                pendingFollowFrame = nil
            }
            if let generation = frame.maneuverPreviewGeneration,
               let lastGeneration = lastPreviewGeneration,
               generation < lastGeneration {
                return
            }
            // A delayed automatic frame from the gesture's starting generation must not reclaim
            // manual ownership. A new selection, pitch/orientation change or recenter increments
            // the generation and is therefore allowed.
            if let generation = frame.maneuverPreviewGeneration,
               let manualGeneration = manualPreviewGeneration,
               generation == manualGeneration {
                return
            }
            state = .maneuverPreview
            let generationChanged = frame.maneuverPreviewGeneration != lastPreviewGeneration
            let targetChanged = lastPreviewManeuverID != target.maneuverID
            let pitchChanged = previous?.pitch != frame.pitch
            let orientationChanged = previous?.orientationMode != frame.orientationMode
            guard generationChanged || targetChanged || pitchChanged || orientationChanged else { return }

            let enteringPreview = !(previous?.cameraState == .maneuverPreview ||
                previous?.cameraState == .maneuverPreviewManual)
            if enteringPreview { previewScale.reset() }

            if previous?.cameraState == .maneuverPreviewManual,
               frame.maneuverPreviewScale == .preserveManual {
                previewScale.preserve(
                    currentDistance: Self.cameraDistance(altitude: map.camera.altitude, pitch: map.camera.pitch),
                    baseDistance: lastPreviewDistance
                )
            } else if frame.maneuverPreviewScale == .defaultFraming,
                      generationChanged, !targetChanged {
                // An explicit recenter while the same maneuver stays selected restores framing.
                previewScale.reset()
            }

            let defaultDistance = NavigationCameraMath.previewDistance(for: target, mode: frame.mode)
            let framingRadius = target.framingPoints.map { target.focusPoint.distance(to: $0) }.max() ?? 0
            let distance = previewScale.distance(
                defaultDistance: defaultDistance,
                framingRadius: framingRadius,
                mode: frame.mode
            )
            let transition = ManeuverPreviewTransition.resolve(
                distanceMeters: lastPreviewTarget.map { $0.focusPoint.distance(to: target.focusPoint) } ?? 0,
                reduceMotion: UIAccessibility.isReduceMotionEnabled
            )
            applyManeuverPreview(target, frame: frame, distance: distance, on: map, transition: transition)

            lastPreviewGeneration = frame.maneuverPreviewGeneration
            lastPreviewManeuverID = target.maneuverID
            lastPreviewDistance = distance
            lastPreviewTarget = target
            manualPreviewGeneration = nil
            return
        }

        // On GPS loss or non-following state, hold camera safely without fabricating movement.
        guard frame.follows, frame.fresh, !frame.gpsSignalLost else { return }

        // Detect an explicit recenter request (return from manual exploration, overview, or preview).
        let isNewRecenter = frame.cameraState == .recentering ||
            (frame.recenterNonce != nil && frame.recenterNonce != lastRecenterNonce && state != .following)

        if state == .recentering {
            // Coalesce incoming GPS frames while a recenter animation is in flight so animations never stack.
            pendingFollowFrame = frame
            metrics.coalescedUpdatesDuringRecenter += 1
            return
        }

        if isNewRecenter {
            lastRecenterNonce = frame.recenterNonce
            lastPreviewManeuverID = nil
            lastPreviewGeneration = nil
            manualPreviewGeneration = nil
            lastPreviewTarget = nil
            lastPreviewDistance = nil
            previewScale.reset()
            performSingleRecenter(frame: frame, effectiveHeading: effectiveHeading, on: map, animated: animated)
            return
        }

        let leavingPreview = state == .maneuverPreview || state == .maneuverPreviewManual
        state = .following
        lastPreviewManeuverID = nil
        lastPreviewGeneration = nil
        manualPreviewGeneration = nil
        lastPreviewTarget = nil
        lastPreviewDistance = nil
        if leavingPreview { previewScale.reset() }
        applySteadyFollow(frame: frame, previous: previous, effectiveHeading: effectiveHeading, on: map, animated: animated)
    }

    private func updatePin(on map: MKMapView, frame: NavigationCameraFrame, pinBearing: Double, animated: Bool) {
        if let pin {
            pin.bearing = pinBearing
            pin.isWalking = frame.walking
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
            newPin.bearing = pinBearing
            pin = newPin
            map.addAnnotation(newPin)
        }
    }

    private func performSingleRecenter(frame: NavigationCameraFrame, effectiveHeading: Double,
                                       on map: MKMapView, animated: Bool) {
        recenterTask?.cancel()
        recenterTask = nil
        pendingFollowFrame = nil
        state = .recentering
        metrics.recenterAnimationsStarted += 1

        // Snap distance directly to targetDistance during recenter so zoom settles in one smooth motion.
        let distance = frame.targetDistance
        lastDistance = distance
        let target = buildFollowCamera(frame: frame, distance: distance, effectiveHeading: effectiveHeading, on: map)
        lastAppliedCamera = AppliedCamera(center: target.centerPoint, distance: distance,
                                          pitch: target.pitch, heading: target.heading)

        if animated {
            UIView.animate(
                withDuration: Self.recenterDuration,
                delay: 0,
                options: [.curveEaseInOut, .beginFromCurrentState, .allowUserInteraction]
            ) {
                map.camera = target.camera
            }
            recenterTask = Task { @MainActor [weak self, weak map] in
                do { try await Task.sleep(for: .milliseconds(Int(Self.recenterDuration * 1_000))) } catch { return }
                guard let self, self.state == .recentering else { return }
                self.recenterTask = nil
                self.state = .following
                self.onRecenterCompleted?()
                if let coalesced = self.pendingFollowFrame, let map {
                    self.pendingFollowFrame = nil
                    let heading = coalesced.isStationary ? (self.lastReliableHeading ?? coalesced.heading) : coalesced.heading
                    self.applySteadyFollow(frame: coalesced, previous: self.lastFrame,
                                           effectiveHeading: heading, on: map, animated: true)
                }
            }
        } else {
            map.setCamera(target.camera, animated: false)
            state = .following
            onRecenterCompleted?()
        }
    }

    private func applySteadyFollow(frame: NavigationCameraFrame, previous: NavigationCameraFrame?,
                                   effectiveHeading: Double, on map: MKMapView, animated: Bool) {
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

        let built = buildFollowCamera(frame: frame, distance: distance, effectiveHeading: effectiveHeading, on: map)
        if let prev = lastAppliedCamera {
            let centerDelta = prev.center.distance(to: built.centerPoint)
            let headingDelta = abs(NavigationMath.delta(prev.heading, built.heading))
            let distDelta = abs(prev.distance - distance)
            let pitchDelta = abs(prev.pitch - built.pitch)
            if centerDelta < 0.8 && headingDelta < 1.0 && distDelta < 5.0 && pitchDelta < 0.5 {
                metrics.skippedRedundantCameraUpdates += 1
                return
            }
        }

        lastAppliedCamera = AppliedCamera(center: built.centerPoint, distance: distance,
                                          pitch: built.pitch, heading: built.heading)
        metrics.steadyFollowUpdatesApplied += 1
        map.setCamera(built.camera, animated: animated)
    }

    private func applyManeuverPreview(_ target: ManeuverPreviewCameraTarget, frame: NavigationCameraFrame,
                                      distance: Double, on map: MKMapView,
                                      transition: ManeuverPreviewTransition) {
        let pitchDegrees: Double = frame.pitch ? 30 : 0
        let heading = frame.orientationMode == .northUp ? 0 : (target.approachBearing ?? 0)
        let camera = MKMapCamera(
            lookingAtCenter: target.focusPoint.coordinate,
            fromDistance: distance,
            pitch: pitchDegrees,
            heading: heading
        )
        lastAppliedCamera = AppliedCamera(center: target.focusPoint, distance: distance,
                                          pitch: pitchDegrees, heading: heading)
        metrics.maneuverPreviewTransitions += 1
        switch transition {
        case let .animated(duration):
            UIView.animate(
                withDuration: duration,
                delay: 0,
                options: [.curveEaseInOut, .beginFromCurrentState, .allowUserInteraction]
            ) {
                map.camera = camera
            }
        case .immediate:
            map.setCamera(camera, animated: false)
        }
    }

    /// Resolves the directional arrow bearing for active guidance.
    /// While walking and stationary, a verified device compass heading lets the pedestrian orient
    /// without altering position or triggering off-route checks; map heading is subtracted once in `rotate(on:)`.
    nonisolated static func resolvedPinBearing(
        walking: Bool,
        isStationary: Bool,
        travelHeading: Double,
        deviceHeading: Double?,
        lastReliableHeading: Double?
    ) -> Double {
        if walking, isStationary, let deviceHeading, deviceHeading.isFinite, (0...360).contains(deviceHeading) {
            return NavigationMath.angle(deviceHeading)
        }
        if isStationary, let lastReliableHeading, lastReliableHeading.isFinite {
            return lastReliableHeading
        }
        if travelHeading.isFinite {
            return NavigationMath.angle(travelHeading)
        }
        return lastReliableHeading ?? 0
    }

    /// Resolves the camera heading strictly according to `orientationMode` so North Up never rotates
    /// with the phone, Course Up uses travel direction only, and Heading Up uses smoothed device heading.
    nonisolated static func resolvedCameraHeading(
        orientationMode: MapOrientationMode,
        travelHeading: Double,
        deviceHeading: Double?,
        lastReliableHeading: Double?
    ) -> Double {
        switch orientationMode {
        case .northUp:
            return 0
        case .headingUp:
            if let deviceHeading, deviceHeading.isFinite, (0...360).contains(deviceHeading) {
                return NavigationMath.angle(deviceHeading)
            }
            return lastReliableHeading ?? travelHeading
        case .courseUp:
            return travelHeading
        }
    }

    private func buildFollowCamera(
        frame: NavigationCameraFrame,
        distance: Double,
        effectiveHeading: Double,
        on map: MKMapView
    ) -> (camera: MKMapCamera, centerPoint: GeoPoint, pitch: Double, heading: Double) {
        let pitchDegrees: Double = frame.pitch ? (frame.walking ? 44 : 52) : 0
        let cameraHeading = Self.resolvedCameraHeading(
            orientationMode: frame.orientationMode,
            travelHeading: effectiveHeading,
            deviceHeading: frame.deviceHeading,
            lastReliableHeading: lastReliableHeading
        )
        let fullAhead = NavigationCameraMath.forwardLookAheadMeters(
            distance: distance,
            pitchDegrees: pitchDegrees,
            viewportHeight: map.bounds.height,
            topInset: frame.topOverlayInset,
            bottomInset: frame.bottomOverlayInset
        )
        let center: GeoPoint
        if frame.orientationMode == .northUp {
            // In North Up, walking centers cleanly on the user while driving keeps a gentle travel look-ahead.
            let northUpAhead = frame.walking ? 0 : min(fullAhead * 0.42, distance * 0.14)
            center = northUpAhead > 1
                ? NavigationCameraFrame.ahead(of: frame.point, heading: effectiveHeading, meters: northUpAhead)
                : frame.point
        } else {
            center = NavigationCameraFrame.ahead(of: frame.point, heading: cameraHeading, meters: fullAhead)
        }
        let camera = MKMapCamera(
            lookingAtCenter: center.coordinate,
            fromDistance: distance,
            pitch: pitchDegrees,
            heading: cameraHeading
        )
        return (camera, center, pitchDegrees, cameraHeading)
    }

    func rotate(on map: MKMapView) {
        guard let pin, let view = map.view(for: pin) as? NavigationMapPinView else { return }
        let isValid = lastFrame?.fresh == true && lastFrame?.gpsSignalLost != true
        view.alpha = isValid ? 1 : 0.45
        view.rotate(relativeHeading: NavigationMath.delta(map.camera.heading, pin.bearing))
    }
}
