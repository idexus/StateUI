// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A box's outline and corners - a layout's, a button's, a rectangle's - as every host draws them.
/// Design: docs/design/host/layout.md#a-box
@_spi(Host) public enum BoxArithmetic {
    /// Converts logical radii to physical drawing order, clockwise from the top left.
    public static func clockwise(_ corners: CornerRadius?, direction: LayoutDirection = .leftToRight) -> [Double] {
        let radii: [Double] = switch corners {
        case .uniform(let radius): [radius, radius, radius, radius]
        case .corners(let topStart, let topEnd, let bottomStart, let bottomEnd):
            direction == .rightToLeft ? [topEnd, topStart, bottomStart, bottomEnd]
                : [topStart, topEnd, bottomEnd, bottomStart]
        case nil: [0, 0, 0, 0]
        }
        return radii.map { $0.isFinite ? max(0, $0) : 0 }
    }

    /// A capsule's corners: a radius past any room - and past it still in a display's pixels - which a rectangle's
    /// drawing fits to half its shorter side, so its ends round whole at every size.
    /// Design: docs/design/host/layout.md#a-box
    public static let capsule = CornerRadius.uniform(1_000_000)

    /// A corner's radius in a room `width` by `height`: round, and no more than half the shorter side - so a radius
    /// past half a wide box's height rounds its ends whole, a capsule, never an oval.
    /// Design: docs/design/host/layout.md#a-box
    public static func fitted(_ radius: Double, width: Double, height: Double) -> Double {
        min(radius, width / 2, height / 2)
    }

    /// The radius `outline`'s corners round by in a room `width` by `height`: none for a rectangle, a rounded one's
    /// as far as the room holds it, half the shorter side for a capsule; none for an oval, which has no corner and
    /// is drawn as an oval.
    /// Design: docs/design/host/layout.md#a-box
    public static func cornerRadius(of outline: BoxShape, width: Double, height: Double) -> Double {
        switch outline {
        case .rectangle, .ellipse: 0
        case .roundedRectangle(let radius): fitted(radius, width: width, height: height)
        case .capsule: min(width, height) / 2
        }
    }

    /// The corners, clockwise from the top left, of the rounded rectangle `outline` is in a room `width` by
    /// `height` - each as `cornerRadius` rounds it, a circle's half its side; nil for an oval of two lengths, which
    /// no rounded rectangle is. What a toolkit shaping a view by its corners alone - glass - takes.
    /// Design: docs/design/host/layout.md#a-box
    public static func roundedCorners(of outline: BoxShape, width: Double, height: Double) -> [Double]? {
        let radius = switch outline {
        case .ellipse: abs(width - height) < 0.5 ? min(width, height) / 2 : nil
        default: Optional(cornerRadius(of: outline, width: width, height: height))
        }
        return radius.map { Array(repeating: $0, count: 4) }
    }

    /// The outline the tree's `value` asks for: a rectangle where it asks none, a rounded one's radius never below
    /// nothing.
    public static func outline(_ value: MemberValue?) -> BoxShape {
        guard let parts = value?.values, let kind = parts.first?.enumeration else { return .rectangle }
        switch kind {
        case 1: return .roundedRectangle(max(0, parts.count > 1 ? parts[1].number ?? 0 : 0))
        case 2: return .ellipse
        case 3: return .capsule
        default: return .rectangle
        }
    }

    /// How wide an outline is drawn: none without a color to draw it in, else as the tree says - one where it says
    /// nothing - never below nothing.
    public static func outlineWidth(stroke: MemberValue?, width: Double?) -> Double {
        guard stroke != nil else { return 0 }
        let width = width ?? 1
        return width.isFinite ? max(0, width) : 0
    }

    /// Whether the platform's own outline stands - a theme's frame around a button: where the tree says neither a
    /// color nor a width of nought for one. A width of nought draws no outline at all, the platform's own neither.
    public static func keepsPlatformOutline(stroke: MemberValue?, width: Double?) -> Bool {
        stroke == nil && (width.map { $0.isFinite && $0 > 0 } ?? true)
    }
}

@_spi(Host) extension ElementValues where Realized == RectangleContract {
    /// Physical corners for the native path, including the direction inherited from the parent.
    @MainActor public var clockwiseCorners: [Double] {
        BoxArithmetic.clockwise(self[RectangleContract.cornerRadius],
                                direction: self[VisualElementContract.layoutDirection] ?? .leftToRight)
    }
}
