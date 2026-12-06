import SwiftUI
import UIKit

enum TransitModePalette {
    static func hex(for mode: TransitVehicleKind) -> String {
        switch mode {
        case .walk: "64748B"
        case .bus: "2563EB"
        case .tram: "DC3659"
        case .subway: "7C3AED"
        case .rail: "047857"
        case .ferry: "087E9C"
        case .trolleybus: "BE6300"
        case .funicular: "A13B96"
        case .other: "475569"
        }
    }

    static func color(for mode: TransitVehicleKind) -> UIColor {
        RouteOverlayManager.color(fromHex: hex(for: mode)) ?? .systemGray
    }

    static func pathColor(for leg: TransitLegDetails) -> String {
        if let hex = leg.colorHex, RouteOverlayManager.color(fromHex: hex) != nil { return hex }
        return hex(for: leg.kind)
    }

    static func foreground(on background: UIColor) -> UIColor {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        guard background.getRed(&red, green: &green, blue: &blue, alpha: nil) else { return .white }
        func linear(_ value: CGFloat) -> CGFloat {
            value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        let luminance = 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
        return luminance > 0.179 ? .black : .white
    }
}

/// A type badge always names the mode. An adjacent line number preserves the operator's color.
struct TransitModeBadge: View {
    let mode: TransitVehicleKind
    var line: String? = nil
    var lineHex: String? = nil

    var body: some View {
        let typeColor = TransitModePalette.color(for: mode)
        HStack(spacing: 5) {
            Image(systemName: mode.symbol)
                .foregroundStyle(Color(uiColor: TransitModePalette.foreground(on: typeColor)))
                .frame(minWidth: 24, minHeight: 24)
                .background(Color(uiColor: typeColor), in: RoundedRectangle(cornerRadius: 6))
                .accessibilityHidden(true)
            Text(mode.title)
                .foregroundStyle(.primary)
            if let line, !line.isEmpty {
                let background = lineHex.flatMap(RouteOverlayManager.color(fromHex:)) ?? typeColor
                Text(line)
                    .foregroundStyle(Color(uiColor: TransitModePalette.foreground(on: background)))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Color(uiColor: background), in: RoundedRectangle(cornerRadius: 6))
            }
        }
        .font(.caption.weight(.semibold))
        .padding(4)
        .padding(.trailing, 3)
        .background(NovaPalette.inset, in: RoundedRectangle(cornerRadius: 9))
        .accessibilityElement(children: .combine)
    }
}
