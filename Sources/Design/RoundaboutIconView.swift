import SwiftUI

/// Custom vector roundabout icon displaying:
/// - full ring track
/// - directional travel arc matching true LHD (clockwise) / RHD (counter-clockwise) traffic
/// - exit arm & arrowhead aligned to actual exit geometry angle
/// - exit number rendered directly INSIDE the center of the roundabout ring (never a side badge).
struct RoundaboutIconView: View {
    let details: RoundaboutDetails
    var foregroundColor: Color = .white
    var size: CGFloat = 46

    var body: some View {
        ZStack {
            Canvas { context, canvasSize in
                let w = canvasSize.width
                let h = canvasSize.height
                let cx = w * 0.5
                let cy = h * 0.50
                let radius = min(w, h) * 0.27
                let strokeW = max(2.2, min(w, h) * 0.085)

                // 1. Subtle complete roundabout ring
                let fullRing = Path(ellipseIn: CGRect(x: cx - radius, y: cy - radius, width: radius * 2, height: radius * 2))
                context.stroke(fullRing, with: .color(foregroundColor.opacity(0.30)), lineWidth: strokeW * 0.85)

                // 2. Entry stem from bottom (6 o'clock -> ring bottom at +90° in Canvas coordinates where +Y is down)
                var entryPath = Path()
                entryPath.move(to: CGPoint(x: cx, y: h * 0.94))
                entryPath.addLine(to: CGPoint(x: cx, y: cy + radius))
                context.stroke(entryPath, with: .color(foregroundColor),
                               style: StrokeStyle(lineWidth: strokeW, lineCap: .round))

                // 3. Convert relative exit angle (0°=up/straight, +90°=right, -90°=left) to Canvas radians
                // Canvas angles: 0 rad = right (+X), +pi/2 = down (+Y), -pi/2 = up (-Y)
                let exitCanvasDeg = details.exitAngleDegrees.map { $0 - 90.0 }
                let arcEnd = exitCanvasDeg ?? (details.drivingSide.isRoundaboutClockwise ? 315.0 : -135.0)
                let startCanvasDeg = 90.0 // bottom entry

                var arcPath = Path()
                // In SwiftUI Path.addArc, `clockwise: true` in screen coordinates (Y down) actually draws
                // counter-clockwise visually on screen!
                // Right-hand traffic travels counter-clockwise visually -> clockwise: true in Y-down coordinates.
                // Left-hand traffic travels clockwise visually -> clockwise: false in Y-down coordinates.
                let pathClockwiseFlag = !details.drivingSide.isRoundaboutClockwise
                arcPath.addArc(
                    center: CGPoint(x: cx, y: cy),
                    radius: radius,
                    startAngle: .degrees(startCanvasDeg),
                    endAngle: .degrees(arcEnd),
                    clockwise: pathClockwiseFlag
                )
                context.stroke(arcPath, with: .color(foregroundColor),
                               style: StrokeStyle(lineWidth: strokeW, lineCap: .round))

                // 4. Exit arm extending outward from ring at exitCanvasDeg + arrowhead
                guard let exitCanvasDeg else { return }
                let rad = exitCanvasDeg * .pi / 180.0
                let ux = cos(rad)
                let uy = sin(rad)
                let armStart = CGPoint(x: cx + ux * radius, y: cy + uy * radius)
                let armLength = min(w, h) * 0.21
                let armEnd = CGPoint(x: armStart.x + ux * armLength, y: armStart.y + uy * armLength)

                var armPath = Path()
                armPath.move(to: armStart)
                armPath.addLine(to: armEnd)
                context.stroke(armPath, with: .color(foregroundColor),
                               style: StrokeStyle(lineWidth: strokeW, lineCap: .round))

                // Arrowhead wings
                let headLen = max(4.5, min(w, h) * 0.13)
                let wingAngle = 2.45 // ~140 degrees back from tip
                let leftWing = CGPoint(
                    x: armEnd.x + cos(rad + wingAngle) * headLen,
                    y: armEnd.y + sin(rad + wingAngle) * headLen
                )
                let rightWing = CGPoint(
                    x: armEnd.x + cos(rad - wingAngle) * headLen,
                    y: armEnd.y + sin(rad - wingAngle) * headLen
                )
                var headPath = Path()
                headPath.move(to: leftWing)
                headPath.addLine(to: armEnd)
                headPath.addLine(to: rightWing)
                context.stroke(headPath, with: .color(foregroundColor),
                               style: StrokeStyle(lineWidth: strokeW * 0.92, lineCap: .round, lineJoin: .round))
            }

            // 5. Exit number directly inside the center of the roundabout ring (only when verified)
            if let exit = details.exitNumber, exit > 0 {
                Text("\(exit)")
                    .font(.system(size: max(10, size * 0.31), weight: .black, design: .rounded).monospacedDigit())
                    .foregroundStyle(foregroundColor)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .accessibilityIdentifier("roundaboutExitNumber.\(exit)")
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityIdentifier(details.exitNumber.map { "roundaboutIcon.exit.\($0)" } ?? "roundaboutIcon.generic")
    }

    private var accessibilityText: String {
        if let exit = details.exitNumber, exit > 0 {
            return String(localized: "Roundabout exit \(exit)")
        }
        return String(localized: "Roundabout")
    }
}
