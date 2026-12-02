import Foundation
import OSLog

enum Diagnostics {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "cz.novamaps.ios"

    static let map = Logger(subsystem: subsystem, category: "map")
    static let search = Logger(subsystem: subsystem, category: "search")
    static let location = Logger(subsystem: subsystem, category: "location")
    static let persistence = Logger(subsystem: subsystem, category: "persistence")
    static let signposter = OSSignposter(subsystem: subsystem, category: "performance")
}
