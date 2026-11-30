// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// One direct child of a split, measured along its parent's axis, including its margins.
@_spi(Host) public struct SplitSlot: Equatable, Sendable {
    /// The child's identity in the renderer.
    public let id: ElementID
    /// The rule for dividing available space.
    public internal(set) var length: GridLength
    /// The least extent requested by the child.
    public let minimum: Double
    /// The greatest extent requested by the child.
    public let maximum: Double?
    /// The natural extent, measured at the available cross-axis constraint.
    public internal(set) var ideal: Double
    /// Whether this child participates in the current arrangement.
    public let isVisible: Bool

    /// Creates a slot, which takes one share unless the author gives it another rule.
    public init(id: ElementID, length: GridLength = .fill, minimum: Double = 0, maximum: Double? = nil,
                ideal: Double = 0, isVisible: Bool = true) {
        self.id = id
        self.length = length
        let lower = max(0, GeometryArithmetic.distance(minimum))
        self.minimum = lower
        self.maximum = maximum.flatMap { $0.isFinite ? max(lower, $0) : nil }
        self.ideal = max(0, GeometryArithmetic.distance(ideal))
        self.isVisible = isVisible
    }

    var lower: Double {
        if case .fixed(let size) = length { return max(0, GeometryArithmetic.distance(size)) }
        return minimum
    }

    var upper: Double {
        if case .fixed = length { return lower }
        return maximum ?? .infinity
    }

    var preferred: Double { min(upper, max(lower, ideal)) }
}
