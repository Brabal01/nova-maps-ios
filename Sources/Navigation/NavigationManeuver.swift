import Foundation

struct NavigationManeuver: Equatable, Sendable {
    enum Kind: String, Hashable, Sendable {
        case unknown, straight, left, right, slightLeft, slightRight, sharpLeft, sharpRight
        case fork, merge, exit, uTurn, roundabout, waypoint, destination

        var symbol: String {
            switch self {
            case .unknown: "location.fill"
            case .straight: "arrow.up"
            case .left, .sharpLeft: "arrow.turn.up.left"
            case .right, .sharpRight: "arrow.turn.up.right"
            case .slightLeft: "arrow.up.left"
            case .slightRight: "arrow.up.right"
            case .fork: "arrow.triangle.branch"
            case .merge: "arrow.merge"
            case .exit: "arrow.up.square"
            case .uTurn: "arrow.uturn.down"
            case .roundabout: "arrow.triangle.2.circlepath"
            case .waypoint: "flag"
            case .destination: "flag.checkered"
            }
        }
    }

    enum Confidence: String, Sendable { case confirmed, providerOnly, unknown, conflict }

    let routeID: UUID
    let legIndex: Int
    let stepIndex: Int
    let step: RouteManeuver
    let location: GeoPoint
    let offset: Double
    var kind: Kind
    var confidence: Confidence
    var exitNumber: Int?
    var stepStartOffset: Double?
    var stepEndOffset: Double?

    var id: UUID { step.id }
    var instruction: String { step.instruction }
    var presentationInstruction: String { step.presentationInstruction }
    var voiceInstruction: String? { confidence == .conflict ? nil : presentationInstruction }
}

enum ManeuverResolver {
    struct Shape {
        let angle: Double?
        let circle: Bool
    }

    static func resolve(_ step: RouteManeuver, routeID: UUID, legIndex: Int, stepIndex: Int,
                        location: GeoPoint, offset: Double, shape: Shape, endsLeg: Bool,
                        finalLeg: Bool) -> NavigationManeuver {
        let text = step.presentationInstruction.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
        let tokens = text.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        let words = tokens.joined(separator: " ")
        let angle = shape.angle
        var kind = NavigationManeuver.Kind.unknown
        var confidence = NavigationManeuver.Confidence.unknown
        var exit: Int?
        if endsLeg, matches(words, #"^(you (have )?arrived|arrive at|destination (is|will be)|dorazili jste|dojeli jste|cil (je|bude)|prijezd do)\b"#) {
            kind = finalLeg ? .destination : .waypoint
            confidence = .providerOnly
        } else if matches(words, #"^(at (the |a )?roundabout|enter (the |a )?roundabout|take (the )?(roundabout|[0-9]+(st|nd|rd|th)? exit (at|from) the roundabout)|na kruhovem objezdu|vjedte na kruhovy objezd|vyjedte z kruhoveho objezdu|na rondelu)\b"#) {
            if shape.circle {
                kind = .roundabout
                confidence = .confirmed
                exit = exitNumber(text)
            } else {
                // The original provider text stays visible while geometry cannot support its interpretation.
                confidence = angle == nil ? .providerOnly : .conflict
            }
        } else if matches(words, #"^(make (a )?u turn|turn around|otocte se|provedte otocku)\b"#) {
            confidence = angle.map { abs($0) >= 145 ? .confirmed : .conflict } ?? .providerOnly
            if confidence == .confirmed { kind = .uTurn }
        } else if matches(words, #"^(take (the )?(left |right )?exit|exit (onto|toward|the)|pouzijte sjezd|sjedte|sjezd)\b"#) {
            kind = .exit
            confidence = .providerOnly
        } else if matches(words, #"^(merge|join (the|onto)|pripojte se|zaradte se)\b"#) {
            kind = .merge
            confidence = .providerOnly
        } else if matches(words, #"^(at the fork|keep (left|right)|stay (left|right)|drzte se (vlevo|vpravo)|na rozvetveni)\b"#) {
            kind = .fork
            confidence = .providerOnly
        } else if matches(words, #"^(go straight|continue straight|projedte rovne|pokracujte rovne|jedte rovne)\b"#) {
            confidence = angle.map { abs($0) <= 23 ? .confirmed : .conflict } ?? .providerOnly
            if confidence == .confirmed { kind = .straight }
        } else if matches(words, #"^(turn|bear|take a (sharp|slight)|odbocte|zahnete|mirne odbocte|ostre odbocte)\b"#) {
            // Look at the verb phrase only. Street names and directional destinations are not cues.
            let command = tokens.prefix(5).prefix { !["onto", "on", "at", "toward", "na", "do", "smerem", "u"].contains($0) }
            let left = command.contains("left") || command.contains("vlevo") || command.contains("doleva")
            let right = command.contains("right") || command.contains("vpravo") || command.contains("doprava")
            if left != right {
                let sign = right ? 1.0 : -1.0
                confidence = angle.map { $0 * sign < -18 || abs($0) >= 160 ? .conflict : .providerOnly } ?? .providerOnly
                if let angle, confidence != .conflict, angle * sign >= 15 {
                    let sharp = command.contains("sharp") || command.contains("sharply") || command.contains("ostre")
                    let slight = command.contains("slight") || command.contains("slightly") || command.contains("mirne") || command.contains("bear")
                    if (sharp && abs(angle) < 85) || (slight && abs(angle) > 85) {
                        confidence = .conflict
                    } else {
                        confidence = .confirmed
                        if sharp { kind = left ? .sharpLeft : .sharpRight }
                        else if slight { kind = left ? .slightLeft : .slightRight }
                        else { kind = left ? .left : .right }
                    }
                }
            }
        }
        return NavigationManeuver(routeID: routeID, legIndex: legIndex, stepIndex: stepIndex,
                                  step: step, location: location, offset: offset, kind: kind,
                                  confidence: confidence, exitNumber: exit)
    }

    private static func matches(_ text: String, _ pattern: String) -> Bool {
        text.range(of: pattern, options: .regularExpression) != nil
    }

    private static func exitNumber(_ text: String) -> Int? {
        let pattern = #"(?<![\d.,])([1-9][0-9]?)(?:st|nd|rd|th|\.)?\s+(exit|vyjezd(?:em)?)\b|\b(exit|vyjezd)\s+(?:number |cislo )?([1-9][0-9]?)(?!(?:\d|[.,]\d))\b"#
        if let regex = try? NSRegularExpression(pattern: pattern),
           let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) {
            for group in [1, 4] {
                if let range = Range(match.range(at: group), in: text) { return Int(text[range]) }
            }
        }
        let ordinals = [["first", "prvni(?:m)?"], ["second", "druhy(?:m)?"], ["third", "treti(?:m)?"],
                        ["fourth", "ctvrty(?:m)?"], ["fifth", "paty(?:m)?"]]
        for (index, pair) in ordinals.enumerated() {
            if matches(text, "\\b(\(pair[0]) exit|\(pair[1]) vyjezd(?:em)?)\\b") { return index + 1 }
        }
        return nil
    }
}
