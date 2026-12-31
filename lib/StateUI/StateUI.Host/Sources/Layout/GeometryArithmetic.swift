// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The distances a host presents: finite signed values, with no toolkit's pixel limit in the shared geometry.
/// Design: docs/design/host/layout.md#finite-distances
@_spi(Host) public enum GeometryArithmetic {
    /// A finite distance as given; not a number or either infinity contributes no distance.
    public static func distance(_ value: Double) -> Double {
        value.isFinite ? value : 0
    }

    /// Whether `length` needs more than `room`: a stack's own length comes back from a toolkit's whole pixels or 32-bit
    /// numbers a last digit short, and its content fits it.
    /// Design: docs/design/host/layout.md#a-stack-in-its-own-room
    static func exceeds(_ length: Double, _ room: Double) -> Bool {
        length - room > 0.001
    }

    /// `points` at `density`, rounded as `rounding` says, as a toolkit's 32-bit pixels; nil where the result is no
    /// finite whole number `Int32` holds, or the density no finite positive number.
    public static func pixels(
        _ points: Double, density: Double = 1, rounding: FloatingPointRoundingRule = .toNearestOrAwayFromZero
    ) -> Int32? {
        guard density.isFinite, density > 0 else { return nil }
        let pixels = points * density
        if rounding == .up || rounding == .down {
            let whole = pixels.rounded()
            if abs(pixels - whole) <= 4 * pixels.ulp { return Int32(exactly: whole) }
        }
        return Int32(exactly: pixels.rounded(rounding))
    }

    static func value(_ value: MemberValue?, for property: PropertyKey) -> MemberValue? {
        guard property == .padding || property == .margin, let numbers = value?.numbers,
              !numbers.allSatisfy(\.isFinite)
        else { return value }
        return .numbers(numbers.map(distance))
    }
}
