// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

/// A semicircle showing the fraction in use. The arc stops at the limit while the number shows any excess.
public struct CapacityGauge: View {
    private let capacity: Capacity
    private static let track = Color(light: Color(hex: 0xe2ebe6), dark: Color(hex: 0x344b44))
    private static let fill = Color(light: Color(hex: 0x16785e), dark: Color(hex: 0x6fd4a9))
    private static let excess = Color(light: Color(hex: 0xd95327), dark: Color(hex: 0xff9a70))
    private static let labelColor = Color(light: Color(hex: 0x153e33), dark: Color(hex: 0xf0fbf6))
    private static let warning = Color(light: Color(hex: 0xb43e1d), dark: Color(hex: 0xffaa83))

    /// Displays a reading in a space up to 200 points wide.
    public init(_ capacity: Capacity) {
        self.capacity = capacity
    }

    /// The label shows the destination immediately. The arc follows the presentation value.
    public var body: some View {
        let over = (capacity.fraction ?? 0) > 1
        let label = capacity.fraction.map { $0 >= 10 ? "999%+" : "\(Int(($0 * 100).rounded()))%" } ?? "—"
        ZStack {
            Canvas(value: capacity) { size, reading in
                let arc = Self.arc(in: size)
                let fraction = reading.fraction ?? 0
                Draw.lineWidth(14)
                Draw.strokeColor(Self.track)
                Draw.strokePath(arc)
                if fraction > 0 {
                    Draw.strokeColor(fraction > 1 ? Self.excess : Self.fill)
                    Draw.strokePath(arc.trimmed(to: min(fraction, 1)))
                }
            }
            .height(106)
            .motionLaw(.eased(.milliseconds(360), curve: .cubicOut))
            Text(label)
                .font(.size(31).weight(.bold))
                .textColor(over ? Self.warning : Self.labelColor)
                .alignment(horizontal: .center, vertical: .bottom)
        }
        .maximumWidth(200)
        .height(106)
        .accessibilityLabel("Capacity used")
        .accessibilityValue(label)
    }

    private static func arc(in size: Size) -> PathGeometry {
        let x = size.width / 2
        let y = size.height - 2
        let r = max(0, min(x - 8, y - 8))
        let k = 0.55228475 * r
        return PathGeometry(from: Point(x: x - r, y: y)) { path in
            path.cubic(to: Point(x: x, y: y - r),
                       control1: Point(x: x - r, y: y - k), control2: Point(x: x - k, y: y - r))
            path.cubic(to: Point(x: x + r, y: y),
                       control1: Point(x: x + k, y: y - r), control2: Point(x: x + r, y: y - k))
        }
    }
}
