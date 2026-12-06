import SwiftUI

/// Unified compact multi-lane guidance strip supporting single and combined directions,
/// straight-through multi-lane highlighting, preferred follow-up lane emphasis, and light/dark themes (Refs 03 & 08).
struct LaneGuidanceStripView: View {
    let guidance: LaneGuidance
    var onDarkBackground: Bool = true
    var compact: Bool = false

    @Environment(\.colorScheme) private var scheme

    private var activeTileFill: Color {
        scheme == .dark
            ? Color(red: 0.000, green: 0.800, blue: 1.000) // luminous cyan #00CCFF (Ref 08)
            : Color(red: 0.000, green: 0.478, blue: 1.000) // vivid blue #007AFF (Ref 03)
    }

    var body: some View {
        let lanes = guidance.lanesInTravelOrder
        let glyphSize: CGFloat = lanes.count > 8 ? 18 : lanes.count > 5 ? 22 : (compact ? 22 : 28)
        HStack(spacing: 0) {
            ForEach(Array(lanes.enumerated()), id: \.offset) { index, lane in
                if index > 0 {
                    DashedLaneDivider()
                        .stroke(
                            Color.white.opacity(scheme == .dark ? 0.28 : 0.34),
                            style: StrokeStyle(lineWidth: 1.25, dash: [4, 3])
                        )
                        .frame(width: 1.5, height: glyphSize * 1.15)
                }

                let isHighlighted = lane.isPreferred || lane.recommended
                LaneGlyphView(
                    lane: lane,
                    onDarkBackground: true,
                    size: glyphSize
                )
                .padding(.horizontal, lanes.count > 6 ? 4 : (compact ? 6 : 12))
                .padding(.vertical, compact ? 4 : 7)
                .frame(maxWidth: compact ? nil : .infinity)
                .background {
                    if lane.isPreferred {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(activeTileFill)
                            .shadow(color: activeTileFill.opacity(scheme == .dark ? 0.50 : 0.28), radius: 8, y: 0)
                    } else if lane.recommended {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(activeTileFill.opacity(0.62))
                    }
                }
                .padding(.horizontal, isHighlighted ? 3 : 1)
            }
        }
        .padding(.horizontal, compact ? 8 : 10)
        .padding(.vertical, compact ? 4 : 5)
        .frame(maxWidth: compact ? nil : .infinity)
        .background(
            NovaPalette.laneStripFill(for: scheme),
            in: RoundedRectangle(cornerRadius: compact ? 12 : 16, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: compact ? 12 : 16, style: .continuous)
                .strokeBorder(
                    scheme == .dark ? NovaPalette.cyanEdge.opacity(0.50) : Color.white.opacity(0.22),
                    lineWidth: 1.1
                )
        )
        .shadow(color: .black.opacity(scheme == .dark ? 0.38 : 0.14), radius: 8, y: 2)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
        .accessibilityIdentifier("navigationLaneGuidance")
    }

    private var accessibilitySummary: String {
        let total = guidance.lanesInTravelOrder.count
        let recommended = guidance.lanesInTravelOrder.enumerated()
            .filter { $0.element.evidence.isRecommendation }
            .map { "\($0.offset + 1)" }
            .joined(separator: ", ")
        if recommended.isEmpty {
            return String(localized: "\(total) lanes, \(guidance.source)")
        }
        return String(localized: "\(total) lanes, use lane \(recommended), \(guidance.source)")
    }
}

private struct DashedLaneDivider: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        return path
    }
}

private struct LaneGlyphView: View {
    let lane: LaneGuidance.Lane
    let onDarkBackground: Bool
    let size: CGFloat

    private func color(for evidence: LaneGuidance.Evidence) -> Color {
        switch evidence {
        case .preferred:
            return .white
        case .recommended:
            return Color.white.opacity(0.96)
        case .compatible:
            return Color.white.opacity(0.68)
        case .available:
            return Color.white.opacity(0.50)
        case .restricted:
            return Color.white.opacity(0.24)
        case .unknown:
            return Color.white.opacity(0.38)
        }
    }

    var body: some View {
        Canvas { context, canvasSize in
            let w = canvasSize.width
            let h = canvasSize.height
            let stemX = w * 0.5
            let baseY = h * 0.88
            let forkY = h * 0.56
            let lineW = max(2.2, size * 0.105)

            var stem = Path()
            stem.move(to: CGPoint(x: stemX, y: baseY))
            stem.addLine(to: CGPoint(x: stemX, y: forkY))
            context.stroke(stem, with: .color(color(for: lane.evidence)),
                           style: StrokeStyle(lineWidth: lineW, lineCap: .round))

            for direction in lane.allowed {
                drawArrow(direction, in: &context, size: canvasSize, stemX: stemX, forkY: forkY, lineW: lineW)
            }
        }
        .frame(width: size, height: size)
    }

    private func drawArrow(
        _ direction: LaneGuidance.Direction,
        in context: inout GraphicsContext,
        size: CGSize,
        stemX: CGFloat,
        forkY: CGFloat,
        lineW: CGFloat
    ) {
        let w = size.width
        let h = size.height
        let arrowColor = color(for: lane.evidence(for: direction))

        if direction == .unknown {
            let radius = max(1.8, lineW * 0.72)
            var dot = Path()
            dot.addEllipse(in: CGRect(x: stemX - radius, y: forkY - radius,
                                      width: radius * 2, height: radius * 2))
            context.fill(dot, with: .color(arrowColor))
            return
        }

        let tip: CGPoint
        let control: CGPoint?

        switch direction {
        case .straight:
            tip = CGPoint(x: stemX, y: h * 0.14)
            control = nil
        case .left:
            tip = CGPoint(x: w * 0.14, y: h * 0.36)
            control = CGPoint(x: stemX, y: h * 0.36)
        case .right:
            tip = CGPoint(x: w * 0.86, y: h * 0.36)
            control = CGPoint(x: stemX, y: h * 0.36)
        case .slightLeft, .mergeLeft:
            tip = CGPoint(x: w * 0.24, y: h * 0.18)
            control = CGPoint(x: stemX, y: h * 0.38)
        case .slightRight, .mergeRight:
            tip = CGPoint(x: w * 0.76, y: h * 0.18)
            control = CGPoint(x: stemX, y: h * 0.38)
        case .sharpLeft:
            tip = CGPoint(x: w * 0.16, y: h * 0.62)
            control = CGPoint(x: stemX * 0.72, y: h * 0.28)
        case .sharpRight:
            tip = CGPoint(x: w * 0.84, y: h * 0.62)
            control = CGPoint(x: w - stemX * 0.72, y: h * 0.28)
        case .uTurn:
            tip = CGPoint(x: w * 0.22, y: h * 0.68)
            control = CGPoint(x: w * 0.22, y: h * 0.18)
        case .unknown:
            return
        }

        var path = Path()
        path.move(to: CGPoint(x: stemX, y: forkY))
        if let control {
            path.addQuadCurve(to: tip, control: control)
        } else {
            path.addLine(to: tip)
        }
        context.stroke(path, with: .color(arrowColor),
                       style: StrokeStyle(lineWidth: lineW, lineCap: .round, lineJoin: .round))

        let prev = control ?? CGPoint(x: stemX, y: forkY)
        let angle = atan2(tip.y - prev.y, tip.x - prev.x)
        let headLen = max(4.2, min(w, h) * 0.22)
        let wing = 2.45
        var head = Path()
        head.move(to: CGPoint(x: tip.x + cos(angle + wing) * headLen, y: tip.y + sin(angle + wing) * headLen))
        head.addLine(to: tip)
        head.addLine(to: CGPoint(x: tip.x + cos(angle - wing) * headLen, y: tip.y + sin(angle - wing) * headLen))
        context.stroke(head, with: .color(arrowColor),
                       style: StrokeStyle(lineWidth: lineW * 0.92, lineCap: .round, lineJoin: .round))
    }
}
