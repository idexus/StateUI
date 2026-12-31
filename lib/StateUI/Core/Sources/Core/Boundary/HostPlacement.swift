// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One child placement delivered to a native layout host.
@_spi(Host) public struct HostPlacement: Equatable, Sendable {
    /// Whether this child only participates in measurement.
    public internal(set) var measuringOnly = false

    /// The child's rectangle in its layout's coordinates.
    public let bounds: Rect

    /// Horizontal drawing translation from the arranged rectangle.
    public let translationX: Double

    /// Vertical drawing translation from the arranged rectangle.
    public let translationY: Double

    /// Clockwise drawing rotation in degrees.
    public let rotation: Double

    /// Horizontal drawing scale.
    public let scaleX: Double

    /// Vertical drawing scale.
    public let scaleY: Double

    /// Drawing opacity from zero to one.
    public let opacity: Double

    /// Back-to-front rank among siblings.
    public let zIndex: Int

    /// Opacity of the optional shade drawn over the child.
    public let shade: Double

    /// The shade of a child whose layout draws none: a number no opacity can be.
    public static let unshaded = Placement.unshaded

    /// A child at `bounds`, drawn moved, turned and scaled, at `opacity`, ranked `zIndex`, under a shade of `shade`.
    public init(
        bounds: Rect, translationX: Double, translationY: Double, rotation: Double, scaleX: Double, scaleY: Double,
        opacity: Double, zIndex: Int, shade: Double
    ) {
        self.bounds = bounds
        self.translationX = translationX
        self.translationY = translationY
        self.rotation = rotation
        self.scaleX = scaleX
        self.scaleY = scaleY
        self.opacity = opacity
        self.zIndex = zIndex
        self.shade = shade
    }
}

/// The places a layout program gives its children, one a child in child order, and the direction they stand in.
@_spi(Host) public struct HostPlacements: Equatable, Sendable {
    /// One place for each child, in child order.
    public let places: [HostPlacement]

    /// The direction the places stand in: right to left only where its layout mirrors and lays out right to left.
    public let direction: LayoutDirection

    /// `places` standing in `direction`.
    public init(places: [HostPlacement], direction: LayoutDirection) {
        self.places = places
        self.direction = direction
    }
}
