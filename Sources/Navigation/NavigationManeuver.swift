import Foundation

struct NavigationManeuver: Equatable, Sendable {
    enum Kind: String, Hashable, Sendable {
        case unknown, straight, left, right, slightLeft, slightRight, sharpLeft, sharpRight
        case keepLeft, keepRight, fork, merge, rampStraight, rampOn, exit, uTurn, roundabout, ferry, waypoint, destination

        var symbol: String {
            switch self {
            case .unknown: "location.fill"
            case .straight: "arrow.up"
            case .left, .sharpLeft: "arrow.turn.up.left"
            case .right, .sharpRight: "arrow.turn.up.right"
            case .slightLeft, .keepLeft: "arrow.up.left"
            case .slightRight, .keepRight: "arrow.up.right"
            case .fork: "arrow.triangle.branch"
            case .merge: "arrow.merge"
            case .rampStraight: "arrow.up.square"
            case .rampOn: "arrow.up.right.square"
            case .exit: "arrow.up.right.square"
            case .uTurn: "arrow.uturn.down"
            case .roundabout: "arrow.triangle.2.circlepath"
            case .ferry: "ferry.fill"
            case .waypoint: "flag"
            case .destination: "flag.checkered"
            }
        }

        var isTurn: Bool {
            switch self {
            case .left, .right, .slightLeft, .slightRight, .sharpLeft, .sharpRight,
                 .uTurn, .roundabout, .exit, .rampStraight, .rampOn, .keepLeft, .keepRight, .fork, .merge:
                return true
            default:
                return false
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
    var roadName: String?
    var roadRef: String?
    var signpost: RouteSignpost?
    var lanes: LaneGuidance?
    var roundabout: RoundaboutDetails? = nil
    var stepStartOffset: Double?
    var stepEndOffset: Double?
    var roadAliases: [String] = []
    var roadReferences: [RoadReference] = []
    var beginRoadName: String? = nil
    var beginRoadRef: String? = nil

    var id: UUID { step.id }
    var instruction: String { step.instruction }
    var primaryRoadLabel: String? { RoadLabel.primary(name: roadName, ref: roadRef) }
    var secondaryRoadRef: String? { RoadLabel.secondaryRef(name: roadName, ref: roadRef) }
    var presentationInstruction: String {
        presentationInstruction(locale: Locale(identifier: Bundle.main.preferredLocalizations.first ?? "en"))
    }

    func presentationInstruction(locale: Locale) -> String {
        if let roundabout, let exit = roundabout.exitNumber {
            return RoundaboutVoiceFormatter.prompt(exitNumber: exit, roadName: primaryRoadLabel,
                                                   distanceMeters: nil, units: .system,
                                                   locale: locale)
        }
        return step.presentationInstruction
    }
    var voiceInstruction: String? { confidence == .conflict ? nil : presentationInstruction }
}

enum ManeuverResolver {
    private static let roundaboutTerm = #"(?:roundabout|kruhov\p{L}* objezd\p{L}*|rondel\p{L}*|kreisverkehr|rond[- ]?point|rotonda|rotatoria|rondzie|rotonde|rotunda)"#
    private static let roundaboutInstruction = #"^(?:(?:at|in|enter|exit|leave|approach|go around|go through|drive around|drive through|continue around|continue through) (?:the |a )?roundabout|take (?:the )?(?:roundabout|[\p{L}\p{N}]+ exit (?:at|from|on) (?:the |a )?roundabout)|(?:z|vyjedte z|vjedte na|projedte) kruhov\p{L}* objezd\p{L}*|na kruhov\p{L}* objezd\p{L}*|na rondelu|kruhovy objezd|(?:im |am )?kreisverkehr|(?:au )?rond[- ]?point|(?:en la )?rotonda|alla rotonda|rotatoria|na rondzie|(?:op de )?rotonde|na rotunda)\b"#
    private static let roundaboutExitWord = #"(?:exit|vyjezd(?:em|u|y)?|ausfahrt|sortie|salida|uscita|wyjazd(?:em|u|y)?|zjazd(?:em|u|y)?|afslag|uitrit|saida)"#

    struct Shape {
        let angle: Double?
        let circle: Bool
    }

    static func resolve(_ step: RouteManeuver, routeID: UUID, legIndex: Int, stepIndex: Int,
                        location: GeoPoint, offset: Double, shape: Shape, endsLeg: Bool,
                        finalLeg: Bool) -> NavigationManeuver {
        // Structured providers (Valhalla, OSRM, Transitous) supply explicit maneuver kinds.
        if let structured = step.structuredKind {
            let mapped = mapStructured(structured, endsLeg: endsLeg, finalLeg: finalLeg)
            let verifiedProviderExit = step.exitNumber.flatMap { $0 > 0 ? $0 : nil }
            let exit = verifiedProviderExit ?? (mapped == .roundabout ? exitNumber(normalized(step.presentationInstruction)) : nil)
            let roundabout: RoundaboutDetails? = mapped == .roundabout
                ? RoundaboutResolver.resolveDetails(
                    exitNumber: exit,
                    turnAngleDegrees: shape.angle,
                    location: location,
                    confidence: verifiedProviderExit != nil ? .providerStructured : .textOnly,
                    unresolvedReason: exit == nil ? "providerStructuredNoOrdinal" : nil
                )
                : nil
            return NavigationManeuver(
                routeID: routeID, legIndex: legIndex, stepIndex: stepIndex,
                step: step, location: location, offset: offset,
                kind: mapped, confidence: .confirmed, exitNumber: exit,
                roadName: step.roadName ?? extractRoadName(from: step.presentationInstruction),
                roadRef: step.roadRef ?? step.signpost?.roadNumbers.first,
                signpost: step.signpost, lanes: step.lanes, roundabout: roundabout,
                roadAliases: step.roadAliases,
                roadReferences: step.roadReferences,
                beginRoadName: step.beginRoadName,
                beginRoadRef: step.beginRoadRef
            )
        }

        let text = normalized(step.presentationInstruction)
        let tokens = text.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        let words = tokens.joined(separator: " ")
        let angle = shape.angle
        var kind = NavigationManeuver.Kind.unknown
        var confidence = NavigationManeuver.Confidence.unknown
        var exit: Int?
        var roundaboutDetails: RoundaboutDetails?

        if endsLeg, matches(words, #"^(you (have )?arrived|arrive at|destination (is|will be)|dorazili jste|dojeli jste|cil (je|bude)|prijezd do|jste v cili)\b"#) {
            kind = finalLeg ? .destination : .waypoint
            confidence = .providerOnly
        } else if isRoundaboutInstruction(words) {
            // V6.2 Milestone 8: Never degrade a reliably identified roundabout to a generic arrow (.unknown)
            // just because a 1st-exit turn has a short arc (< 105°).
            kind = .roundabout
            let verifiedProviderExit = step.exitNumber.flatMap { $0 > 0 ? $0 : nil }
            exit = verifiedProviderExit ?? exitNumber(text)
            confidence = shape.circle ? .confirmed : .providerOnly
            roundaboutDetails = RoundaboutResolver.resolveDetails(
                exitNumber: exit,
                turnAngleDegrees: angle,
                location: location,
                confidence: verifiedProviderExit != nil ? .providerStructured : (shape.circle ? .textAndGeometry : .textOnly),
                unresolvedReason: exit == nil ? "textInstructionWithoutOrdinal" : nil
            )
        } else if matches(words, #"^(make (a )?u turn|turn around|otocte se|provedte otocku|otocka)\b"#) {
            confidence = angle.map { abs($0) >= 145 ? .confirmed : .conflict } ?? .providerOnly
            if confidence == .confirmed { kind = .uTurn }
        } else if matches(words, #"^(take (the )?(left |right )?exit|exit (onto|toward|the)|pouzijte sjezd|sjedte|sjezd)\b"#) {
            kind = .exit
            confidence = .providerOnly
        } else if matches(words, #"^(take (the )?ramp|najedte|pouzijte najezd|najezd)\b"#) {
            kind = .rampOn
            confidence = .providerOnly
        } else if matches(words, #"^(merge|join (the|onto)|pripojte se|zaradte se)\b"#) {
            kind = .merge
            confidence = .providerOnly
        } else if matches(words, #"^(at the fork|keep (left|right)|stay (left|right)|drzte se (vlevo|vpravo|doleva|doprava)|na rozvetveni)\b"#) {
            if words.contains("left") || words.contains("vlevo") || words.contains("doleva") {
                kind = .keepLeft
            } else if words.contains("right") || words.contains("vpravo") || words.contains("doprava") {
                kind = .keepRight
            } else {
                kind = .fork
            }
            confidence = .providerOnly
        } else if matches(words, #"^(go straight|continue straight|projedte rovne|pokracujte rovne|jedte rovne)\b"#) {
            if let angle {
                confidence = abs(angle) <= 28 ? .confirmed : .conflict
                if confidence == .confirmed { kind = .straight }
            } else {
                kind = .straight
                confidence = .providerOnly
            }
        } else if matches(words, #"^(turn|bear|take a (sharp|slight)|odbocte|zahnete|mirne odbocte|ostre odbocte|mirne|ostre)\b"#) {
            let command = tokens.prefix(6).prefix { !["onto", "on", "at", "toward", "na", "do", "smerem", "u"].contains($0) }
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
                } else if confidence == .providerOnly {
                    kind = left ? .left : .right
                }
            }
        }

        return NavigationManeuver(
            routeID: routeID, legIndex: legIndex, stepIndex: stepIndex,
            step: step, location: location, offset: offset,
            kind: kind, confidence: confidence, exitNumber: exit,
            roadName: step.roadName ?? extractRoadName(from: step.presentationInstruction),
            roadRef: step.roadRef ?? step.signpost?.roadNumbers.first,
            signpost: step.signpost, lanes: step.lanes, roundabout: roundaboutDetails,
            roadAliases: step.roadAliases,
            roadReferences: step.roadReferences,
            beginRoadName: step.beginRoadName,
            beginRoadRef: step.beginRoadRef
        )
    }

    private static func mapStructured(_ kind: StructuredManeuverKind, endsLeg: Bool, finalLeg: Bool) -> NavigationManeuver.Kind {
        switch kind {
        case .unknown: .unknown
        case .depart, .straight: .straight
        case .left: .left
        case .right: .right
        case .slightLeft: .slightLeft
        case .slightRight: .slightRight
        case .sharpLeft: .sharpLeft
        case .sharpRight: .sharpRight
        case .keepLeft: .keepLeft
        case .keepRight: .keepRight
        case .merge: .merge
        case .rampStraight: .rampStraight
        case .rampOn: .rampOn
        case .rampOff, .exit: .exit
        case .uTurn: .uTurn
        case .roundaboutEnter, .roundaboutExit: .roundabout
        case .ferry: .ferry
        case .waypoint: .waypoint
        case .destination: endsLeg ? (finalLeg ? .destination : .waypoint) : .destination
        }
    }

    private static func normalized(_ raw: String) -> String {
        raw.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }

    private static func matches(_ text: String, _ pattern: String) -> Bool {
        text.range(of: pattern, options: .regularExpression) != nil
    }

    static func extractRoadName(from instruction: String) -> String? {
        let trimmed = instruction.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // Strip leading roundabout/maneuver clauses so Czech "Na kruhovém objezdu pokračujte na Vejdovského"
        // never matches the initial "Na " preposition.
        let leadingClauses = [
            #"^\s*(?:na\s+kruhov[ée]m\s+objezdu|vje[dď]te\s+na\s+kruhov[ýy]\s+objezd|vyje[dď]te\s+z\s+kruhov[ée]ho\s+objezdu|na\s+rondelu)\s*,?\s*"#,
            #"^\s*(?:at\s+the\s+roundabout|enter\s+the\s+roundabout|exit\s+the\s+roundabout|in\s+the\s+roundabout)\s*,?\s*"#,
            #"^\s*(?:im\s+kreisverkehr|am\s+kreisverkehr|au\s+rond-point|en\s+la\s+rotonda|alla\s+rotonda|na\s+rondzie)\s*,?\s*"#
        ]
        var cleaned = trimmed
        for clause in leadingClauses {
            cleaned = cleaned.replacingOccurrences(of: clause, with: "", options: [.regularExpression, .caseInsensitive])
        }

        // Prefer the LAST destination preposition match so compound instructions ("Take the 1st exit onto X")
        // yield only the pure street name "X".
        let patterns = [
            #"—\s*([^.,;]+)$"#,
            #"(?:^|\s)(?:onto|toward|towards|into)\s+([^.,;]+)"#,
            #"(?:^|\s)(?:na\s+ulici|na\s+silnici|do\s+ulice|směrem\s+na|směrem\s+do)\s+([^.,;]+)"#,
            #"(?:^|\s)(?:na|do)\s+([^.,;]+)"#,
            #"(?:^|\s)(?:on|sur|vers|auf|nach|in\s+richtung|en|hacia|via|su)\s+([^.,;]+)"#
        ]

        let forbiddenTokens = [
            "pokračujte", "pokracujte", "continue", "odbočte", "odbocte", "turn",
            "kruhovém", "kruhovem", "kruhový", "kruhovy", "roundabout", "rondelu",
            "použijte", "pouzijte", "výjezd", "vyjezd", "exit", "take", "enter", "head"
        ]

        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { continue }
            let matches = regex.matches(in: cleaned, range: NSRange(cleaned.startIndex..., in: cleaned))
            for match in matches.reversed() {
                guard let range = Range(match.range(at: 1), in: cleaned) else { continue }
                let candidate = cleaned[range].trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters))
                guard candidate.count >= 2 && candidate.count <= 60 else { continue }
                let folded = candidate.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
                let words = Set(folded.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init))
                if words.isDisjoint(with: forbiddenTokens) {
                    return candidate
                }
            }
        }
        return nil
    }

    /// Detects a roundabout maneuver from the localized instruction without turning ordinary
    /// turns into roundabouts (for example a street actually named "U Kruhového objezdu").
    static func isRoundaboutInstruction(_ text: String) -> Bool {
        let folded = normalized(text)
        if matches(folded, roundaboutInstruction) { return true }

        // Explicit roundabout verb forms that do not start the sentence, e.g.
        // "Použijte druhý výjezd na kruhovém objezdu" or "Go around the roundabout and take exit 2".
        if matches(folded, #"^(?:pouzijte|vezmete|vyjedte|sjedte|vjedte|projedte|take|use|enter|keep).{0,90}\#(roundaboutTerm)"#) {
            return true
        }
        if matches(folded, #"(?:go|drive|continue|walk|turn) (?:around|through|onto|into) (?:the |a )?\#(roundaboutTerm)"#) {
            return true
        }
        // An explicit exit ordinal next to roundabout terminology is strong enough even when the
        // provider uses a sentence opening we do not enumerate.
        if matches(folded, #"(?:\#(roundaboutTerm)).{0,60}(?:\#(roundaboutExitWord))|(?:\#(roundaboutExitWord)).{0,60}(?:\#(roundaboutTerm))"#) {
            return true
        }
        return false
    }

    /// Extracts an exit ordinal from a localized roundabout instruction.
    /// Numeric road references are rejected: "Silnice 55" / "Route 55 exit" never becomes exit 55.
    static func exitNumber(_ text: String) -> Int? {
        let folded = normalized(text)
        // 1. A number immediately followed by an exit word. Ordinal suffixes and a decimal point
        //    are accepted; plain numbers require an explicit "take/use" cue so a road reference
        //    before the word "exit" cannot be mistaken for an ordinal.
        let numberBeforeExit = #"(?<![\p{L}\d.,])([1-9]|1[0-2])(st|nd|rd|th|e|er|a|o|\.|º|ª)?\s+\#(roundaboutExitWord)\b"#
        if let regex = try? NSRegularExpression(pattern: numberBeforeExit, options: [.caseInsensitive]) {
            let range = NSRange(folded.startIndex..., in: folded)
            for match in regex.matches(in: folded, range: range) {
                let suffix = Range(match.range(at: 2), in: folded).map { String(folded[$0]) } ?? ""
                let prefix = String(folded[folded.startIndex..<Range(match.range, in: folded)!.lowerBound])
                    .suffix(28)
                    .lowercased()
                let hasTakeCue = ["take", "use", "using", "pouzijte", "vezmete", "vyjedte", "sjedte", "vjedte"]
                    .contains { prefix.contains($0) }
                if !suffix.isEmpty || hasTakeCue,
                   let value = Range(match.range(at: 1), in: folded).flatMap({ Int(folded[$0]) }) {
                    return value
                }
            }
        }

        // 2. "Exit 3", "exit number 3", "výjezd 3".
        let exitBeforeNumber = #"\b\#(roundaboutExitWord)\s+(?:(?:number|no|cislo|numero|nummer)\s*)?([1-9]|1[0-2])(?!(?:\d|[.,]\d))\b"#
        if let regex = try? NSRegularExpression(pattern: exitBeforeNumber, options: [.caseInsensitive]),
           let match = regex.firstMatch(in: folded, range: NSRange(folded.startIndex..., in: folded)),
           let range = Range(match.range(at: 1), in: folded),
           let value = Int(folded[range]) {
            return value
        }

        // 3. Localized word ordinals (Czech, English and the existing international set).
        let ordinals = [
            "first|prvni(?:m|ho)?|erste[nr]?|premier(?:e)?|primer[ao]?|prim[ao]|pierwsz(?:y|ym)|eerste|primeir[ao]",
            "second|druh(?:y|ym|eho)|zweite[nr]?|deuxieme|segund[ao]|second[ao]|drug(?:i|im)|tweede",
            "third|treti(?:m|ho)?|dritte[nr]?|troisieme|tercer[ao]?|terz[ao]|trzec(?:i|im)|derde|terceir[ao]",
            "fourth|ctvrt(?:y|ym|eho)|vierte[nr]?|quatrieme|cuart[ao]|quart[ao]|czwart(?:y|ym)|vierde",
            "fifth|pat(?:y|ym|eho)|funfte[nr]?|cinquieme|quint[ao]|piat(?:y|ym)|vijfde",
            "sixth|sest(?:y|ym|eho)|sechste[nr]?", "seventh|sedm(?:y|ym|eho)|siebte[nr]?",
            "eighth|osm(?:y|ym|eho)|achte[nr]?", "ninth|devat(?:y|ym|eho)|neunte[nr]?",
            "tenth|desat(?:y|ym|eho)|zehnte[nr]?",
            "eleventh|jedenact(?:y|ym|eho)|elfte[nr]?",
            "twelfth|dvanact(?:y|ym|eho)|zwolfte[nr]?"
        ]
        return ordinals.firstIndex {
            matches(folded, "\\b(?:\($0))\\s+\(roundaboutExitWord)\\b")
        }.map { $0 + 1 }
    }
}
