import MapKit
import OSLog

@MainActor
final class AppleRoutingProvider: RoutingProvider {
    func options(for leg: LegRequest) async throws -> [LegOption] {
        guard leg.mode != .transit else { throw RoutingIssue.unsupportedMode }
        if leg.mode == .cycling {
            if #available(iOS 26, *) {
                // Supported on iOS 26+
            } else {
                throw RoutingIssue.unsupportedMode
            }
        }
        let request = Self.makeRequest(leg)
        let directions = MKDirections(request: request)
        do {
            try Task.checkCancellation()
            let response = try await withTaskCancellationHandler {
                try await directions.calculate()
            } onCancel: {
                Task { @MainActor in directions.cancel() }
            }
            try Task.checkCancellation()
            return response.routes.map { route in
                let steps = route.steps.map { step in
                    RouteManeuver(instruction: step.instructions, notice: step.notice, distance: step.distance,
                                  geometry: Self.geometry(step.polyline), source: .appleDirections)
                }
                return LegOption(name: route.name, distance: route.distance, duration: route.expectedTravelTime,
                                 geometry: Self.geometry(route.polyline), steps: steps, notices: route.advisoryNotices,
                                 tolls: leg.mode == .driving ? RouteFact(appleValue: route.hasTolls) : .unavailable,
                                 highways: leg.mode == .driving ? RouteFact(appleValue: route.hasHighways) : .unavailable,
                                 providerMetadata: .apple)
            }
        } catch {
            if Task.isCancelled || error is CancellationError { throw CancellationError() }
            let failure = error as NSError
            if failure.domain == NSURLErrorDomain && [
                NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost
            ].contains(failure.code) { throw RoutingIssue.offline }
            if failure.domain == MKError.errorDomain {
                if failure.code == MKError.Code.loadingThrottled.rawValue { throw RoutingIssue.throttled }
                if failure.code == MKError.Code.directionsNotFound.rawValue { throw RoutingIssue.noRoute }
            }
            Diagnostics.map.error("Directions failed, error code \(failure.code, privacy: .public)")
            throw RoutingIssue.unavailable
        }
    }

    static func makeRequest(_ leg: LegRequest) -> MKDirections.Request {
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: leg.start.coordinate))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: leg.end.coordinate))
        switch leg.mode {
        case .driving: request.transportType = .automobile
        case .walking: request.transportType = .walking
        case .cycling:
            if #available(iOS 26, *) {
                request.transportType = .cycling
            } else {
                request.transportType = .walking
            }
        case .transit:
            request.transportType = .transit
        }
        if leg.mode.supportsDrivingPreferences {
            request.highwayPreference = leg.preferences.avoidHighways ? .avoid : .any
            request.tollPreference = leg.preferences.avoidTolls ? .avoid : .any
        }
        request.requestsAlternateRoutes = leg.wantsAlternatives
        switch leg.schedule {
        case .now: break
        case let .depart(date): request.departureDate = date
        case let .arrive(date): request.arrivalDate = date
        }
        return request
    }

    private static func geometry(_ line: MKPolyline) -> [GeoPoint] {
        let points = line.points()
        return (0..<line.pointCount).compactMap { GeoPoint(coordinate: points[$0].coordinate) }
    }
}
