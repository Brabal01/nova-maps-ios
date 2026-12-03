import Foundation

/// Immutable, provider-independent traffic paint for one continuous route leg.
///
/// The type is intentionally a plain value model: it owns no renderer, no `CGPath` and no
/// CoreGraphics state. V6.4.1 build 21 removes the custom `draw` implementation that consumed it,
/// while keeping the traffic data pipeline (slicing, deterministic segment identity, diagnostics)
/// intact so native band overlays can be rebuilt on top of the same source of truth.
struct DrivingRoutePaint: Equatable {
    let congestion: [TrafficRouteSlicer.SlicedSegment]
    let traveled: [GeoPoint]

    static func make(legs: [[GeoPoint]], segments: [TrafficSegment], traveledMeters: Double = 0) -> [Self] {
        var providerOffset = 0.0
        var traveledRemaining = traveledMeters
        return legs.map { points in
            let length = TrafficRouteSlicer.polylineLength(points)
            let paint = Self(
                congestion: TrafficRouteSlicer.slice(polyline: points, segments: segments,
                                                     routeStartOffset: providerOffset),
                traveled: TrafficRouteSlicer.prefix(of: points, through: traveledRemaining)
            )
            providerOffset += length
            traveledRemaining -= length
            return paint
        }
    }
}
