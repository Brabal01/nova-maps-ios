import CoreGraphics
import Foundation

/// Intelligent ETA bubble placement and screen-space collision solver for alternative routes (audit F-022).
enum ETABubbleLayout {
    struct CandidateBubble: Equatable, Sendable {
        let routeID: UUID
        let isSelected: Bool
        let candidateAnchors: [GeoPoint]
        let estimatedSize: CGSize
    }

    struct Placement: Equatable, Sendable {
        let routeID: UUID
        let anchor: GeoPoint
        let isSelected: Bool
    }

    /// Computes ordered candidate anchor points for `route`, ranked by maximum spatial separation from
    /// all `otherRoutes` so each alternative's bubble sits on its own unique divergent branch.
    static func rankedUniqueAnchors(
        for route: [GeoPoint],
        against otherRoutes: [[GeoPoint]],
        candidateFractions: [Double] = [0.50, 0.35, 0.65, 0.25, 0.75, 0.42, 0.58]
    ) -> [GeoPoint] {
        guard !route.isEmpty else { return [] }
        if route.count == 1 { return [route[0]] }

        let totalLength = TrafficRouteSlicer.polylineLength(route)
        guard totalLength > 1 else { return [route[route.count / 2]] }

        // Downsample other routes for fast distance checks
        let otherSamples: [[GeoPoint]] = otherRoutes.map { other in
            guard other.count > 24 else { return other }
            let strideStep = max(1, other.count / 24)
            return stride(from: 0, to: other.count, by: strideStep).map { other[$0] }
        }

        var scored: [(point: GeoPoint, score: Double)] = []
        for fraction in candidateFractions {
            guard let pt = TrafficRouteSlicer.point(atOffsetMeters: totalLength * fraction, along: route) else { continue }
            let minOtherDist: Double
            if otherSamples.isEmpty {
                // Single route: prefer center (0.50)
                minOtherDist = 1_000 - abs(fraction - 0.50) * 500
            } else {
                var nearest = Double.infinity
                for other in otherSamples {
                    for opt in other {
                        let d = pt.distance(to: opt)
                        if d < nearest { nearest = d }
                    }
                }
                // Slight tie-breaker favoring middle third over extreme ends
                let centerBonus = (1.0 - abs(fraction - 0.50)) * 25.0
                minOtherDist = (nearest.isFinite ? nearest : 0) + centerBonus
            }
            scored.append((pt, minOtherDist))
        }

        return scored.sorted { $0.score > $1.score }.map(\.point)
    }

    /// Resolves screen-space collisions across alternative ETA bubbles, always prioritizing the selected route,
    /// protecting top/bottom UI safe zones, and omitting overcrowded secondary bubbles only when no clean slot exists.
    static func resolveCollisions(
        bubbles: [CandidateBubble],
        mapSize: CGSize,
        topInset: CGFloat,
        bottomInset: CGFloat,
        horizontalPadding: CGFloat = 12,
        project: (GeoPoint) -> CGPoint
    ) -> [Placement] {
        guard mapSize.width > 60, mapSize.height > 60 else {
            return bubbles.compactMap { b in
                b.candidateAnchors.first.map { Placement(routeID: b.routeID, anchor: $0, isSelected: b.isSelected) }
            }
        }

        let safeRect = CGRect(
            x: horizontalPadding,
            y: max(12, topInset + 8),
            width: max(40, mapSize.width - horizontalPadding * 2),
            height: max(40, mapSize.height - max(12, topInset + 8) - max(12, bottomInset + 8))
        )

        // Selected route ALWAYS gets first choice of slot
        let ordered = bubbles.sorted { lhs, rhs in
            if lhs.isSelected != rhs.isSelected { return lhs.isSelected }
            return false
        }

        var placedRects: [CGRect] = []
        var placements: [Placement] = []

        for bubble in ordered {
            var chosen: (GeoPoint, CGRect)?
            for anchor in bubble.candidateAnchors {
                let pt = project(anchor)
                let rect = CGRect(
                    x: pt.x - bubble.estimatedSize.width * 0.5,
                    y: pt.y - bubble.estimatedSize.height,
                    width: bubble.estimatedSize.width,
                    height: bubble.estimatedSize.height
                ).insetBy(dx: -4, dy: -4)

                let withinSafe = safeRect.contains(rect)
                let collides = placedRects.contains { $0.intersects(rect) }
                if withinSafe && !collides {
                    chosen = (anchor, rect)
                    break
                }
            }

            // If no slot was strictly inside safeRect, try any non-colliding slot for the selected route
            if chosen == nil && bubble.isSelected {
                for anchor in bubble.candidateAnchors {
                    let pt = project(anchor)
                    let rect = CGRect(
                        x: pt.x - bubble.estimatedSize.width * 0.5,
                        y: pt.y - bubble.estimatedSize.height,
                        width: bubble.estimatedSize.width,
                        height: bubble.estimatedSize.height
                    ).insetBy(dx: -4, dy: -4)
                    if !placedRects.contains(where: { $0.intersects(rect) }) {
                        chosen = (anchor, rect)
                        break
                    }
                }
            }

            if let chosen {
                placedRects.append(chosen.1)
                placements.append(Placement(routeID: bubble.routeID, anchor: chosen.0, isSelected: bubble.isSelected))
            } else if bubble.isSelected, let fallback = bubble.candidateAnchors.first {
                placements.append(Placement(routeID: bubble.routeID, anchor: fallback, isSelected: true))
            }
        }

        return placements
    }
}
