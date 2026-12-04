import SwiftUI

/// Unified compact multi-lane guidance strip supporting single and combined directions,
/// straight-through multi-lane highlighting, preferred follow-up lane emphasis, and light/dark themes.
struct LaneGuidanceStripView: View {
    let guidance: LaneGuidance
    var onDarkBackground: Bool = true
    var compact: Bool = false

    var body: some View {
        let lanes = guidance.lanesInTravelOrder
        let glyphSize: CGFloat = lanes.count > 8 ? 18 : lanes.count > 5 ? 22 : (compact ? 22 : 28)
        HStack(spacing: lanes.count > 6 ? 3 : (compact ? 4 : 6)) {
            ForEach(Array(lanes.enumerated()), id: \.offset) { index, lane in
                if index > 0 {
                    Rectangle()
                        .fill(dividerColor)
                        .frame(width: 1, height: glyphSize * 0.82)
                }
                LaneGlyphView(
                    lane: lane,
                    onDarkBackground: onDarkBackground,
                    size: glyphSize
                )
                .padding(.horizontal, lanes.count > 6 ? 2 : (compact ? 3 : 5))
                .padding(.vertical, compact ? 2 : 4)
                .background {
                    if lane.isPreferred {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(NovaPalette.accent.opacity(onDarkBackground ? 0.34 : 0.16))
                    } else if lane.recommended {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(NovaPalette.accent.opacity(onDarkBackground ? 0.18 : 0.10))
                    }
                }
            }
        }
        .padding(.horizontal, compact ? 8 : 12)
        .padding(.vertical, compact ? 4 : 6)
        .frame(maxWidth: compact ? nil : .infinity)
        .background {
            if onDarkBackground {
                Color.black.opacity(0.22)
            } else {
                NovaPalette.inset.opacity(0.65)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: compact ? 10 : 12, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
        .accessibilityIdentifier("navigationLaneGuidance")
    }

    private var dividerColor: Color {
        onDarkBackground ? Color.white.opacity(0.18) : Color.primary.opacity(0.14)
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

private struct LaneGlyphView: View {
    let lane: LaneGuidance.Lane
    let onDarkBackground: Bool
    let size: CGFloat

    private func color(for evidence: LaneGuidance.Evidence) -> Color {
        switch evidence {
        case .preferred:
            return onDarkBackground ? .white : NovaPalette.accent
        case .recommended:
            return onDarkBackground ? Color.white.opacity(0.95) : Color.primary
        case .compatible:
            return onDarkBackground ? Color.white.opacity(0.62) : Color.primary.opacity(0.66)
        case .available:
            return onDarkBackground ? Color.white.opacity(0.38) : Color.secondary.opacity(0.44)
        case .restricted:
            return onDarkBackground ? Color.white.opacity(0.18) : Color.secondary.opacity(0.26)
        case .unknown:
            return onDarkBackground ? Color.white.opacity(0.30) : Color.secondary.opacity(0.36)
        }
    }

    var body: some View {
        Canvas { context, canvasSize in
            let w = canvasSize.width
            let h = canvasSize.height
            let stemX = w * 0.5
            let baseY = h * 0.88
            let forkY = h * 0.56
            let lineW = max(2.0, size * 0.095)

            // Shared vertical entry stem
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

        // `unknown` is a real state: no dedicated arrow is mapped. Draw a neutral marker instead
        // of inventing a straight arrow.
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
        let headLen = max(4.2, min(w, h) * 0.21)
        let wing = 2.45
        var head = Path()
        head.move(to: CGPoint(x: tip.x + cos(angle + wing) * headLen, y: tip.y + sin(angle + wing) * headLen))
        head.addLine(to: tip)
        head.addLine(to: CGPoint(x: tip.x + cos(angle - wing) * headLen, y: tip.y + sin(angle - wing) * headLen))
        context.stroke(head, with: .color(arrowColor),
                       style: StrokeStyle(lineWidth: lineW * 0.92, lineCap: .round, lineJoin: .round))
    }
}
