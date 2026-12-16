// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A rectangle, drawn as a shape - with square corners, or rounded ones.
///
///     Rectangle()
///         .fill(.cornflowerBlue)
///         .cornerRadius(8)
///         .height(60)
///
/// The plainest thing a host draws: a block of color, a bar of a chart, a
/// placeholder, a line one point thick. Being a shape, it takes a brush, an
/// outline and everything else the shape tier declares.
///
/// It has no size of its own: give it a `height`, a `width` or a
/// layout that stretches it, or it draws nothing.
public struct Rectangle: FilledShape, CorneredShape, RectangleProperties {
    /// The node this control describes.
    public var node: Node

    /// A rectangle with square corners; use `.fill(_:)` or `.stroke(_:)` to paint it.
    public init() {
        node = Node(contract: RectangleContract.self)
    }
}

/// `Rectangle`'s own properties, shared by the control and its
/// `Style<Rectangle>`.
public protocol RectangleProperties: PropertyContainer {}

extension RectangleProperties {
    /// The same radius on all four corners, in device units. 0 - the default -
    /// is a square corner.
    public func cornerRadius(_ value: Double) -> Modified {
        setValue(RectangleContract.cornerRadius, .uniform(value))
    }

    /// Logical radii in device units. Start is on the right in a right-to-left layout.
    ///
    ///     Rectangle()
    ///         .cornerRadius(topStart: 16, topEnd: 16, bottomStart: 0, bottomEnd: 0)
    ///         .fill(.whiteSmoke)
    ///
    /// A card rounded along the top and flush along the bottom.
    public func cornerRadius(
        topStart: Double,
        topEnd: Double,
        bottomStart: Double,
        bottomEnd: Double
    ) -> Modified {
        setValue(
            RectangleContract.cornerRadius,
            .corners(topStart: topStart, topEnd: topEnd, bottomStart: bottomStart, bottomEnd: bottomEnd))
    }
}

extension Rectangle {
    /// `cornerRadius` from a state, `$x`: the host animates the property to each new
    /// value, and no view is rebuilt for it.
    public func cornerRadius(_ state: Binding<Double>) -> Modified {
        twin(RectangleContract.cornerRadius, carrying: state)
    }
}
