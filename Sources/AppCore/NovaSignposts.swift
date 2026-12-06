import Foundation
import OSLog

/// Lightweight zero-PII Instruments signposts for measuring search, radar, map, and navigation phases.
/// Never pass raw user queries, addresses, or exact GPS coordinates to signpost messages.
enum NovaSignposts {
    static let search = OSSignposter(subsystem: "cz.novamaps.ios", category: "search")
    static let radar = OSSignposter(subsystem: "cz.novamaps.ios", category: "radar")
    static let map = OSSignposter(subsystem: "cz.novamaps.ios", category: "map")
    static let navigation = OSSignposter(subsystem: "cz.novamaps.ios", category: "navigation")
    static let panel = OSSignposter(subsystem: "cz.novamaps.ios", category: "panel")
}
