import Foundation

/// Directed travel-time matrix produced by an authorized routing provider. `durations[i][j]` is the
/// estimated travel time from point i to point j; a missing entry is unknown, never zero.
struct TravelTimeMatrix: Equatable, Sendable {
    let points: [GeoPoint]
    let durations: [[TimeInterval?]]
    let distances: [[Double?]]
    let provider: RoutingProviderKind
    let isStaticEstimate: Bool
    let generatedAt: Date

    var count: Int { points.count }

    var isUsable: Bool {
        guard count >= 2, durations.count == count, distances.count == count else { return false }
        return durations.allSatisfy { $0.count == count } && distances.allSatisfy { $0.count == count }
    }

    func duration(from: Int, to: Int) -> TimeInterval? {
        guard durations.indices.contains(from), durations[from].indices.contains(to) else { return nil }
        return durations[from][to]
    }

    func distance(from: Int, to: Int) -> Double? {
        guard distances.indices.contains(from), distances[from].indices.contains(to) else { return nil }
        return distances[from][to]
    }
}

enum OptimizationMethod: String, Equatable, Sendable {
    case exact
    case constraintAware
    case heuristic

    var title: String {
        switch self {
        case .exact: String(localized: "Exact travel-time order")
        case .constraintAware: String(localized: "Constraint-aware order")
        case .heuristic: String(localized: "Bounded heuristic order")
        }
    }
}

struct ItineraryOptimizationResult: Equatable, Sendable {
    let order: [UUID]
    let method: OptimizationMethod
    let matrixDuration: TimeInterval
    let originalMatrixDuration: TimeInterval
    let estimatedSavings: TimeInterval
    let isMeaningful: Bool
    let hardConstraintsSatisfied: Bool
}

enum ItineraryOptimizationError: Error, Equatable, Sendable {
    case insufficientStops
    case invalidMatrix
    case missingMatrixEntry
    case unsupportedMode
    case unsupportedPreferences
    case unsupportedProvider
    case noFeasibleOrder
    case providerUnavailable
    case throttled
    case consentRequired
    case tooManyLocations
    case missingLocation
    case routeValidationFailed
}

/// Cross-provider optimization is opt-in, revocable and stored locally. It never changes the
/// selected routing provider for the final route.
enum OptimizationSettings {
    static let crossProviderConsentKey = "routing.optimization.crossProviderConsent.v1"

    static func crossProviderConsent(defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: crossProviderConsentKey) as? Bool ?? false
    }

    static func setCrossProviderConsent(_ value: Bool, defaults: UserDefaults = .standard) {
        defaults.set(value, forKey: crossProviderConsentKey)
    }
}

enum ItineraryOptimizer {
    static let meaningfulSavingSeconds: TimeInterval = 60
    static let meaningfulSavingRatio: Double = 0.02
    static let maximumExactFreeStops = 8

    static func optimize(draft: RouteDraft, matrix: TravelTimeMatrix,
                         now: Date = Date()) throws -> ItineraryOptimizationResult {
        let waypoints = draft.ordered
        guard waypoints.count >= 3 else { throw ItineraryOptimizationError.insufficientStops }
        guard draft.mode != .transit else { throw ItineraryOptimizationError.unsupportedMode }
        guard matrix.isUsable, matrix.count == waypoints.count else {
            throw ItineraryOptimizationError.invalidMatrix
        }

        let originalOrder = Array(waypoints.indices)
        let originalDuration = try duration(of: originalOrder, matrix: matrix)
        let hasHardConstraints = waypoints.contains {
            ($0.timeWindow?.isHard == true) || $0.openingHoursRequirement == .requireOpen
        }
        let fixedEndpoints = draft.fixOrigin && draft.fixDestination
        let movablePositions = freePositions(in: waypoints, draft: draft)
        guard !movablePositions.isEmpty else {
            return ItineraryOptimizationResult(
                order: waypoints.map(\.id), method: .exact,
                matrixDuration: originalDuration, originalMatrixDuration: originalDuration,
                estimatedSavings: 0, isMeaningful: false, hardConstraintsSatisfied: true
            )
        }

        let candidate: (indices: [Int], method: OptimizationMethod)
        if hasHardConstraints || !fixedEndpoints || movablePositions.count > maximumExactFreeStops {
            candidate = try constraintAwareCandidate(
                waypoints: waypoints, original: originalOrder, freePositions: movablePositions,
                matrix: matrix, draft: draft, now: now,
                useExhaustive: hasHardConstraints && fixedEndpoints && movablePositions.count <= maximumExactFreeStops
            )
        } else {
            candidate = (indices: try exactCandidate(waypoints: waypoints, matrix: matrix, draft: draft),
                         method: .exact)
        }

        let candidateDuration = try duration(of: candidate.indices, matrix: matrix)
        let savings = max(0, originalDuration - candidateDuration)
        let ratio = originalDuration > 0 ? savings / originalDuration : 0
        let meaningful = savings >= meaningfulSavingSeconds && ratio >= meaningfulSavingRatio
        let order = meaningful ? candidate.indices.map { waypoints[$0].id } : waypoints.map(\.id)
        let resultDuration = meaningful ? candidateDuration : originalDuration
        let feasible = meaningful
            ? scheduleIsFeasible(order: candidate.indices, waypoints: waypoints, matrix: matrix,
                                 draft: draft, now: now)
            : true
        if meaningful && !feasible { throw ItineraryOptimizationError.noFeasibleOrder }
        return ItineraryOptimizationResult(
            order: order, method: candidate.method,
            matrixDuration: resultDuration, originalMatrixDuration: originalDuration,
            estimatedSavings: meaningful ? savings : 0, isMeaningful: meaningful,
            hardConstraintsSatisfied: true
        )
    }

    // MARK: - Exact fixed-endpoint search

    private static func exactCandidate(waypoints: [RouteWaypoint], matrix: TravelTimeMatrix,
                                       draft: RouteDraft) throws -> [Int] {
        let anchors = anchorPositions(in: waypoints, draft: draft)
        guard anchors.first == 0, anchors.last == waypoints.count - 1, anchors.count >= 2 else {
            throw ItineraryOptimizationError.invalidMatrix
        }
        var result: [Int] = []
        for (left, right) in zip(anchors, anchors.dropFirst()) {
            let free = Array((left + 1)..<right)
            let segment = try shortestSegment(start: left, end: right, free: free, matrix: matrix)
            if result.isEmpty { result.append(contentsOf: segment) }
            else { result.append(contentsOf: segment.dropFirst()) }
        }
        return result
    }

    /// Held-Karp shortest path through the free nodes between two fixed anchors.
    private static func shortestSegment(start: Int, end: Int, free: [Int],
                                        matrix: TravelTimeMatrix) throws -> [Int] {
        if free.isEmpty { return [start, end] }
        let count = free.count
        guard count <= 16 else { throw ItineraryOptimizationError.tooManyLocations }
        let size = 1 << count
        var cost = Array(repeating: Array<Double?>(repeating: nil, count: count), count: size)
        var previous = Array(repeating: Array<Int?>(repeating: nil, count: count), count: size)

        for index in 0..<count {
            guard let value = matrix.duration(from: start, to: free[index]) else {
                throw ItineraryOptimizationError.missingMatrixEntry
            }
            cost[1 << index][index] = value
        }
        if count > 1 {
            for mask in 1..<size {
                for last in 0..<count where mask & (1 << last) != 0 {
                    guard let base = cost[mask][last] else { continue }
                    for next in 0..<count where mask & (1 << next) == 0 {
                        guard let step = matrix.duration(from: free[last], to: free[next]) else { continue }
                        let newMask = mask | (1 << next)
                        let candidate = base + step
                        if cost[newMask][next] == nil || candidate < cost[newMask][next]! {
                            cost[newMask][next] = candidate
                            previous[newMask][next] = last
                        }
                    }
                }
            }
        }

        let full = size - 1
        var bestLast: Int?
        var bestCost: Double?
        for last in 0..<count {
            guard let base = cost[full][last],
                  let tail = matrix.duration(from: free[last], to: end) else { continue }
            let total = base + tail
            if bestCost == nil || total < bestCost! {
                bestCost = total
                bestLast = last
            }
        }
        guard var last = bestLast else { throw ItineraryOptimizationError.missingMatrixEntry }
        var reversed: [Int] = []
        var mask = full
        while true {
            reversed.append(free[last])
            guard let prior = previous[mask][last] else { break }
            mask &= ~(1 << last)
            last = prior
        }
        return [start] + reversed.reversed() + [end]
    }

    // MARK: - Constraint-aware and unbounded-endpoint search

    private static func constraintAwareCandidate(
        waypoints: [RouteWaypoint], original: [Int], freePositions: [Int],
        matrix: TravelTimeMatrix, draft: RouteDraft, now: Date, useExhaustive: Bool
    ) throws -> (indices: [Int], method: OptimizationMethod) {
        let freeNodes = freePositions.map { original[$0] }
        var best: (order: [Int], cost: TimeInterval)?

        func consider(_ assignment: [Int]) {
            var order = original
            for (position, node) in zip(freePositions, assignment) { order[position] = node }
            guard let cost = try? duration(of: order, matrix: matrix) else { return }
            guard scheduleIsFeasible(order: order, waypoints: waypoints, matrix: matrix,
                                     draft: draft, now: now) else { return }
            if best == nil || cost < best!.cost { best = (order, cost) }
        }

        if useExhaustive {
            for permutation in permutations(freeNodes) { consider(permutation) }
            guard let best else { throw ItineraryOptimizationError.noFeasibleOrder }
            return (best.order, .constraintAware)
        }

        // Bounded deterministic local search for unlocked endpoints or larger itineraries.
        var current = original
        for (position, node) in zip(freePositions, freeNodes) { current[position] = node }
        guard let currentCost = try? duration(of: current, matrix: matrix) else {
            throw ItineraryOptimizationError.missingMatrixEntry
        }
        var currentFeasible = scheduleIsFeasible(order: current, waypoints: waypoints,
                                                 matrix: matrix, draft: draft, now: now)
        var currentCostValue = currentCost
        if currentFeasible { best = (current, currentCostValue) }

        for _ in 0..<4 {
            var improved = false
            for left in freePositions {
                for right in freePositions where right > left {
                    var candidate = current
                    candidate.swapAt(left, right)
                    guard let cost = try? duration(of: candidate, matrix: matrix),
                          cost + 0.5 < currentCostValue else { continue }
                    let feasible = scheduleIsFeasible(order: candidate, waypoints: waypoints,
                                                      matrix: matrix, draft: draft, now: now)
                    if feasible || (!currentFeasible && !useExhaustive) {
                        current = candidate
                        currentCostValue = cost
                        currentFeasible = feasible
                        improved = true
                        if feasible && (best == nil || cost < best!.cost) { best = (candidate, cost) }
                    }
                }
            }
            // Directed segment reversal catches reorderings a swap cannot express.
            for leftIndex in 0..<freePositions.count {
                for rightIndex in (leftIndex + 1)..<freePositions.count {
                    var candidate = current
                    let left = freePositions[leftIndex]
                    let right = freePositions[rightIndex]
                    candidate.replaceSubrange(left...right, with: candidate[left...right].reversed())
                    guard let cost = try? duration(of: candidate, matrix: matrix),
                          cost + 0.5 < currentCostValue else { continue }
                    let feasible = scheduleIsFeasible(order: candidate, waypoints: waypoints,
                                                      matrix: matrix, draft: draft, now: now)
                    if feasible || (!currentFeasible && !useExhaustive) {
                        current = candidate
                        currentCostValue = cost
                        currentFeasible = feasible
                        improved = true
                        if feasible && (best == nil || cost < best!.cost) { best = (candidate, cost) }
                    }
                }
            }
            if !improved { break }
        }

        if let best { return (best.order, .heuristic) }
        throw ItineraryOptimizationError.noFeasibleOrder
    }

    // MARK: - Schedule feasibility against matrix durations

    private static func scheduleIsFeasible(order: [Int], waypoints: [RouteWaypoint],
                                           matrix: TravelTimeMatrix, draft: RouteDraft,
                                           now: Date) -> Bool {
        guard order.count == waypoints.count else { return false }
        var start: Date
        switch draft.schedule {
        case .now: start = now
        case let .depart(date): start = date
        case let .arrive(deadline):
            var nominal: TimeInterval = 0
            for index in 0..<(order.count - 1) {
                guard let leg = matrix.duration(from: order[index], to: order[index + 1]) else { return false }
                nominal += leg
                if index + 1 < order.count - 1 {
                    nominal += waypoints[order[index + 1]].plannedVisit
                }
            }
            start = deadline.addingTimeInterval(-nominal)
        }
        if start < now.addingTimeInterval(-1) { return false }

        for _ in 0..<4 {
            var cursor = start
            var hardConflict = false
            for index in 0..<(order.count - 1) {
                guard let leg = matrix.duration(from: order[index], to: order[index + 1]) else { return false }
                let arrival = cursor.addingTimeInterval(leg)
                let waypoint = waypoints[order[index + 1]]
                let evaluation = ItineraryScheduler.evaluate(waypoint: waypoint,
                                                             index: index + 1, arrival: arrival)
                if evaluation.conflicts.contains(where: \.isHard) { hardConflict = true; break }
                cursor = arrival.addingTimeInterval(evaluation.waiting + waypoint.plannedVisit)
            }
            if hardConflict { return false }
            if case let .arrive(deadline) = draft.schedule {
                let delta = cursor.timeIntervalSince(deadline)
                if abs(delta) < 1 { return true }
                start = start.addingTimeInterval(-delta)
            } else {
                return true
            }
        }
        return true
    }

    // MARK: - Helpers

    private static func duration(of order: [Int], matrix: TravelTimeMatrix) throws -> TimeInterval {
        guard order.count >= 2 else { return 0 }
        var total: TimeInterval = 0
        for index in 0..<(order.count - 1) {
            guard let value = matrix.duration(from: order[index], to: order[index + 1]) else {
                throw ItineraryOptimizationError.missingMatrixEntry
            }
            total += max(0, value)
        }
        return total
    }

    private static func anchorPositions(in waypoints: [RouteWaypoint], draft: RouteDraft) -> [Int] {
        var anchors = Set<Int>()
        if draft.fixOrigin { anchors.insert(0) }
        if draft.fixDestination { anchors.insert(waypoints.count - 1) }
        for (index, waypoint) in waypoints.enumerated() where waypoint.isLocked {
            anchors.insert(index)
        }
        return anchors.sorted()
    }

    private static func freePositions(in waypoints: [RouteWaypoint], draft: RouteDraft) -> [Int] {
        let anchors = Set(anchorPositions(in: waypoints, draft: draft))
        return waypoints.indices.filter { !anchors.contains($0) }
    }

    private static func permutations<T>(_ values: [T]) -> [[T]] {
        guard values.count > 1 else { return [values] }
        var result: [[T]] = []
        result.reserveCapacity(values.count == 8 ? 40_320 : 720)
        func recurse(_ prefix: [T], _ remaining: [T]) {
            if remaining.isEmpty {
                result.append(prefix)
                return
            }
            for index in remaining.indices {
                var next = remaining
                let value = next.remove(at: index)
                recurse(prefix + [value], next)
            }
        }
        recurse([], values)
        return result
    }
}

// MARK: - Matrix providers

@MainActor
protocol TravelTimeMatrixProviding {
    var provider: RoutingProviderKind { get }
    func matrix(for points: [GeoPoint], mode: RouteMode,
                preferences: RoutePreferences) async throws -> TravelTimeMatrix
}

@MainActor
final class ValhallaMatrixProvider: TravelTimeMatrixProviding {
    let provider: RoutingProviderKind = .valhalla
    private let endpoint: URL
    private let session: URLSession

    init(endpoint: URL = URL(string: "https://valhalla1.openstreetmap.de/sources_to_targets")!,
         session: URLSession = .shared) {
        self.endpoint = endpoint
        self.session = session
    }

    func matrix(for points: [GeoPoint], mode: RouteMode,
                preferences: RoutePreferences) async throws -> TravelTimeMatrix {
        guard points.count >= 2, points.count <= 10 else {
            throw points.count > 10 ? ItineraryOptimizationError.tooManyLocations
                : ItineraryOptimizationError.insufficientStops
        }
        guard let costing = ValhallaRoutingProvider.costing(for: mode) else {
            throw ItineraryOptimizationError.unsupportedMode
        }
        let body = try Self.makeRequestBody(points: points, costing: costing, preferences: preferences)
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.httpBody = body
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("NovaMaps-iOS/2.0 (optimization)", forHTTPHeaderField: "User-Agent")

        do {
            try Task.checkCancellation()
            let (data, response) = try await session.data(for: request)
            try Task.checkCancellation()
            if let http = response as? HTTPURLResponse {
                if http.statusCode == 429 { throw ItineraryOptimizationError.throttled }
                if http.statusCode == 400 { throw ItineraryOptimizationError.invalidMatrix }
                if !(200...299).contains(http.statusCode) {
                    throw ItineraryOptimizationError.providerUnavailable
                }
            }
            return try Self.decode(data, points: points, provider: .valhalla)
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as ItineraryOptimizationError {
            throw error
        } catch {
            let ns = error as NSError
            if ns.domain == NSURLErrorDomain && [
                NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost
            ].contains(ns.code) {
                throw ItineraryOptimizationError.providerUnavailable
            }
            throw ItineraryOptimizationError.providerUnavailable
        }
    }

    static func makeRequestBody(points: [GeoPoint], costing: String,
                                preferences: RoutePreferences) throws -> Data {
        let locations = points.map { ["lat": $0.latitude, "lon": $0.longitude] }
        var payload: [String: Any] = [
            "sources": locations,
            "targets": locations,
            "costing": costing,
            "units": "kilometers"
        ]
        if costing == "auto" {
            var options: [String: Any] = [:]
            if preferences.avoidHighways { options["use_highways"] = 0.0 }
            if preferences.avoidTolls { options["use_tolls"] = 0.0 }
            if preferences.avoidFerries { options["use_ferries"] = 0.0 }
            if !options.isEmpty { payload["costing_options"] = ["auto": options] }
        }
        guard JSONSerialization.isValidJSONObject(payload) else {
            throw ItineraryOptimizationError.invalidMatrix
        }
        return try JSONSerialization.data(withJSONObject: payload)
    }

    static func decode(_ data: Data, points: [GeoPoint],
                       provider: RoutingProviderKind) throws -> TravelTimeMatrix {
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rows = object["sources_to_targets"] as? [[[String: Any]]],
              rows.count == points.count else {
            throw ItineraryOptimizationError.invalidMatrix
        }
        var durations = Array(repeating: Array<TimeInterval?>(repeating: nil, count: points.count),
                              count: points.count)
        var distances = Array(repeating: Array<Double?>(repeating: nil, count: points.count),
                              count: points.count)
        for row in rows {
            for entry in row {
                guard let from = entry["from_index"] as? Int, let to = entry["to_index"] as? Int,
                      durations.indices.contains(from), distances.indices.contains(to) else { continue }
                if let time = entry["time"] as? Double, time.isFinite, time >= 0 {
                    durations[from][to] = time
                } else if let time = entry["time"] as? Int, time >= 0 {
                    durations[from][to] = TimeInterval(time)
                }
                if let distance = entry["distance"] as? Double, distance.isFinite, distance >= 0 {
                    distances[from][to] = distance * 1_000
                } else if let distance = entry["distance"] as? Int, distance >= 0 {
                    distances[from][to] = Double(distance) * 1_000
                }
            }
        }
        return TravelTimeMatrix(points: points, durations: durations, distances: distances,
                                provider: provider, isStaticEstimate: true, generatedAt: Date())
    }
}

@MainActor
final class OSRMMatrixProvider: TravelTimeMatrixProviding {
    let provider: RoutingProviderKind = .osrm
    private let baseURL: URL
    private let session: URLSession

    init(baseURL: URL = URL(string: "https://router.project-osrm.org/table/v1")!,
         session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
    }

    func matrix(for points: [GeoPoint], mode: RouteMode,
                preferences: RoutePreferences) async throws -> TravelTimeMatrix {
        guard points.count >= 2, points.count <= 10 else {
            throw points.count > 10 ? ItineraryOptimizationError.tooManyLocations
                : ItineraryOptimizationError.insufficientStops
        }
        guard !preferences.avoidHighways, !preferences.avoidTolls, !preferences.avoidFerries else {
            throw ItineraryOptimizationError.unsupportedPreferences
        }
        let profile: String
        switch mode {
        case .driving: profile = "driving"
        case .walking: profile = "foot"
        case .cycling: profile = "bike"
        case .transit: throw ItineraryOptimizationError.unsupportedMode
        }
        guard let url = Self.makeURL(baseURL: baseURL, profile: profile, points: points) else {
            throw ItineraryOptimizationError.invalidMatrix
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.setValue("NovaMaps-iOS/2.0 (optimization)", forHTTPHeaderField: "User-Agent")
        do {
            try Task.checkCancellation()
            let (data, response) = try await session.data(for: request)
            try Task.checkCancellation()
            if let http = response as? HTTPURLResponse {
                if http.statusCode == 429 { throw ItineraryOptimizationError.throttled }
                if !(200...299).contains(http.statusCode) {
                    throw ItineraryOptimizationError.providerUnavailable
                }
            }
            return try Self.decode(data, points: points, provider: .osrm)
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as ItineraryOptimizationError {
            throw error
        } catch {
            throw ItineraryOptimizationError.providerUnavailable
        }
    }

    static func makeURL(baseURL: URL, profile: String, points: [GeoPoint]) -> URL? {
        let coordinates = points
            .map { "\($0.longitude),\($0.latitude)" }
            .joined(separator: ";")
        let path = baseURL.appendingPathComponent(profile).appendingPathComponent(coordinates)
        guard var components = URLComponents(url: path, resolvingAgainstBaseURL: false) else { return nil }
        components.queryItems = [URLQueryItem(name: "annotations", value: "duration,distance")]
        return components.url
    }

    static func decode(_ data: Data, points: [GeoPoint],
                       provider: RoutingProviderKind) throws -> TravelTimeMatrix {
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              object["code"] as? String == "Ok",
              let rawDurations = object["durations"] as? [[Any]],
              rawDurations.count == points.count,
              let rawDistances = object["distances"] as? [[Any]],
              rawDistances.count == points.count else {
            throw ItineraryOptimizationError.invalidMatrix
        }
        let durations = rawDurations.map { row in
            row.map { value -> TimeInterval? in
                guard let number = value as? NSNumber, number.doubleValue >= 0 else { return nil }
                return number.doubleValue
            }
        }
        let distances = rawDistances.map { row in
            row.map { value -> Double? in
                guard let number = value as? NSNumber, number.doubleValue >= 0 else { return nil }
                return number.doubleValue
            }
        }
        return TravelTimeMatrix(points: points, durations: durations, distances: distances,
                                provider: provider, isStaticEstimate: true, generatedAt: Date())
    }
}
