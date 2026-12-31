// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Where a view's insets stand along its edges, the same on every host: each against the edge of the safe rectangle
/// the insets outside it left, taking its depth and its spacing of it; the content draws in the whole room and stands
/// clear in what stays safe.
/// Design: docs/design/host/layout.md#insets-along-a-views-edges
@_spi(Host) public enum SafeAreaInsetArithmetic {
    /// One inset as the arithmetic takes it: its side, its spacing from what it leaves inside, and whether it shows -
    /// one hidden takes nothing.
    public struct Band: Equatable, Sendable {
        /// The side it stands on.
        public var side: RoomSide
        /// How far what it leaves stands from it: less than nothing overlaps it.
        public var spacing: Double
        /// Whether it shows.
        public var shows: Bool

        /// A band on `side`, `spacing` from what it leaves.
        public init(side: RoomSide, spacing: Double, shows: Bool = true) {
            (self.side, self.spacing, self.shows) = (side, spacing, shows)
        }
    }

    /// What an inset measured `depth` deep, `spacing` from what it leaves, takes of `available`: nothing where it is
    /// nothing deep; else its depth no deeper than the room, with its spacing, never less than nothing nor more than
    /// the room - so a spacing below nothing overlaps the inset alone, never what stands outside it. A depth or a
    /// spacing that is no number counts as nothing; a room unbounded (`.infinity`) bounds nothing.
    public static func reserved(depth: Double, spacing: Double, available: Double) -> Double {
        let available = available.isNaN ? 0 : max(0, available)
        let depth = min(available, max(0, depth.orNothing))
        guard depth > 0 else { return 0 }
        return min(available, max(0, depth + spacing.orNothing))
    }

    /// Where `bands` stand, the outermost first, in a room whose content may draw in `whole`, stands clear in `safe`,
    /// and whose insets' ground may reach out to `ground`: each band against the edge of what the bands outside it
    /// left of `safe`, as deep as `depth` measures it across that, its ground out to what they left of `ground`.
    public static func allocate(
        _ bands: [Band], whole: Rect, safe: Rect, ground: Rect, depth: (_ band: Int, _ across: Double) -> Double
    ) -> InsetAllocation {
        var safe = Sides(safe)
        var reach = Sides(ground)
        var places: [InsetAllocation.Place] = []
        for (index, band) in bands.enumerated() {
            let side = band.side
            let available = safe.length(along: side)
            let measured = band.shows ? depth(index, safe.length(across: side)) : 0
            let deep = min(available, max(0, measured.orNothing))
            let taken = band.shows ? reserved(depth: deep, spacing: band.spacing, available: available) : 0

            let edge = safe[side]
            var layer = safe
            layer[side.opposite] = edge + side.inward * deep
            var owned = reach
            owned[side] = side.inward > 0 ? min(reach[side], edge) : max(reach[side], edge)
            owned[side.opposite] = layer[side.opposite]
            places.append(InsetAllocation.Place(layer: layer.rect, ground: deep > 0 ? owned.rect : layer.rect,
                                                reserved: taken, side: side))
            guard deep > 0 else { continue }
            // What it took, its gap with it, is no ground of any inset inside it.
            safe[side] = edge + side.inward * taken
            reach[side] = safe[side]
        }
        return InsetAllocation(places: places, safe: safe.rect, whole: whole, ground: reach.rect)
    }

    /// The size a view asks in `proposal` with `bands` around its content, the outermost first: each band measured
    /// (`band`) in what the bands outside it left of the proposal across its side, then the content (`content`) in
    /// what they all left - but on the sides it runs under (`runsUnder`, top, left, bottom, right), where it reaches
    /// out under them.
    public static func size(
        _ bands: [Band], proposal: (width: Double?, height: Double?),
        runsUnder: (top: Bool, left: Bool, bottom: Bool, right: Bool),
        band: (_ band: Int, _ width: Double?, _ height: Double?) -> Size,
        content: (_ width: Double?, _ height: Double?) -> Size
    ) -> Size {
        var (width, height) = (proposal.width, proposal.height)
        var (takenAcross, takenDown) = (0.0, 0.0)
        var (clearAcross, clearDown) = (0.0, 0.0)
        var (needed, neededDown) = (0.0, 0.0)
        for (index, each) in bands.enumerated() where each.shows {
            let side = each.side
            let measured = side.runsAcross ? band(index, width, nil) : band(index, nil, height)
            let (deep, along) = side.runsAcross ? (measured.height, measured.width) : (measured.width, measured.height)
            guard deep.orNothing > 0 else { continue }
            let room = side.runsAcross ? height : width
            let taken = reserved(depth: deep, spacing: each.spacing, available: room ?? .infinity)
            let under = switch side {
            case .top: runsUnder.top
            case .left: runsUnder.left
            case .bottom: runsUnder.bottom
            case .right: runsUnder.right
            }
            if side.runsAcross {
                needed = max(needed, takenAcross + along)
                neededDown = max(neededDown, takenDown + deep)
                takenDown += taken
                height = height.map { max(0, $0 - taken) }
                if !under { clearDown += taken }
            } else {
                needed = max(needed, takenAcross + deep)
                neededDown = max(neededDown, takenDown + along)
                takenAcross += taken
                width = width.map { max(0, $0 - taken) }
                if !under { clearAcross += taken }
            }
        }
        let fitted = content(
            proposal.width.map { max(0, $0 - clearAcross) }, proposal.height.map { max(0, $0 - clearDown) })
        return Size(width: max(needed, clearAcross + fitted.width), height: max(neededDown, clearDown + fitted.height))
    }
}

/// A rectangle by its four edges' places, the room an allocation works in.
private struct Sides {
    var top: Double
    var left: Double
    var bottom: Double
    var right: Double

    init(_ rect: Rect) {
        (top, left) = (rect.y, rect.x)
        (bottom, right) = (rect.y + max(0, rect.height), rect.x + max(0, rect.width))
    }

    var rect: Rect { Rect(x: left, y: top, width: max(0, right - left), height: max(0, bottom - top)) }

    subscript(side: RoomSide) -> Double {
        get {
            switch side {
            case .top: top
            case .left: left
            case .bottom: bottom
            case .right: right
            }
        }
        set {
            switch side {
            case .top: top = newValue
            case .left: left = newValue
            case .bottom: bottom = newValue
            case .right: right = newValue
            }
        }
    }

    /// How long the rectangle is from `side` to its opposite.
    func length(along side: RoomSide) -> Double { side.runsAcross ? max(0, bottom - top) : max(0, right - left) }

    /// How long the rectangle is along `side`.
    func length(across side: RoomSide) -> Double { side.runsAcross ? max(0, right - left) : max(0, bottom - top) }
}

extension RoomSide {
    /// The side across the room from this one.
    fileprivate var opposite: RoomSide {
        switch self {
        case .top: .bottom
        case .left: .right
        case .bottom: .top
        case .right: .left
        }
    }

    /// Which way the room's inside lies from this side, along its coordinate: down from the top, right from the left.
    fileprivate var inward: Double { self == .top || self == .left ? 1 : -1 }
}

extension Double {
    /// The number, or nothing where it is no finite number.
    fileprivate var orNothing: Double { isFinite ? self : 0 }
}
