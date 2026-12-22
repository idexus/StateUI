// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Where an arrangement of pages - a stack, tabs, a sidebar view - stands its own insets, and the room they leave it,
/// the same on every host: around its pages and its bars, so no page runs under one.
/// Design: docs/design/host/layout.md#an-arrangements-insets
@_spi(Host) public struct ArrangementPlaces {
    /// Each inset and where its layer stands in the arrangement's room, the outermost first.
    public let insets: [(inset: MountedElement, frame: Rect)]
    /// The space the arrangement stands in between them, in the coordinates of its room: past an inset nothing more
    /// covers it, on any other side what covered the room still does.
    public let space: LayoutSpace
}

extension MountedElement {
    /// Whether a host whose arrangement is a view stands this one in a frame of its own: every arrangement, holding insets or
    /// none yet, so its first one written later finds the frame standing where the window holds it.
    /// Design: docs/design/host/layout.md#an-arrangements-insets
    public var standsInAFrame: Bool { isArrangement }

    /// The insets standing around this arrangement, the outermost first - the last written; none for any other view.
    /// Design: docs/design/host/layout.md#an-arrangements-insets
    public var arrangementInsets: [MountedElement] {
        guard isArrangement else { return [] }
        return slots.filter { $0.type == .safeAreaInset && $0.lifecycle == .active }.reversed()
    }

    /// Where this arrangement's insets stand in `space`, each layer measured (`measure`) across its side, and what
    /// they leave the arrangement; nil where it holds none.
    /// Design: docs/design/host/layout.md#an-arrangements-insets
    public func arrangementPlaces(
        in space: LayoutSpace, measure: (_ view: MountedElement, _ width: Double?, _ height: Double?) -> Size
    ) -> ArrangementPlaces? {
        Self.places(of: arrangementBands, in: space, measure: measure)
    }

    /// Where the insets of the arrangements around this page stand in `space`, the outermost arrangement's first -
    /// those further in than `arrangement` alone, where one is given - and what they leave the page; nil for none: a
    /// host whose window shows every arrangement's bars itself stands them all in the one room under its bars.
    /// Design: docs/design/host/layout.md#an-arrangements-insets
    public func placesAroundPage(
        past arrangement: MountedElement? = nil, in space: LayoutSpace,
        measure: (_ view: MountedElement, _ width: Double?, _ height: Double?) -> Size
    ) -> ArrangementPlaces? {
        let around = arrangementsAround
        let inner = around.firstIndex { $0 === arrangement }.map { Array(around[($0 + 1)...]) } ?? around
        return Self.places(of: inner.flatMap(\.arrangementBands), in: space, measure: measure)
    }

    private typealias Standing = (inset: MountedElement, layer: MountedElement, band: SafeAreaInsetArithmetic.Band)

    private static func places(
        of standing: [Standing], in space: LayoutSpace,
        measure: (_ view: MountedElement, _ width: Double?, _ height: Double?) -> Size
    ) -> ArrangementPlaces? {
        guard !standing.isEmpty else { return nil }
        let allocation = SafeAreaInsetArithmetic.allocate(
            standing.map(\.band), whole: space.whole, safe: space.safe, ground: space.ground
        ) { index, across in
            let runsAcross = standing[index].band.side.runsAcross
            let size = measure(standing[index].layer, runsAcross ? across : nil, runsAcross ? nil : across)
            return runsAcross ? size.height : size.width
        }
        // The arrangement stands clear of every inset, and out to the room's own edge where none stands.
        let taken = Set(allocation.places.filter { $0.reserved > 0 }.map(\.side))
        let whole = allocation.room(under: Set(RoomSide.allCases).subtracting(taken))
        return ArrangementPlaces(
            insets: zip(standing, allocation.places).map { ($0.inset, $1.layer) },
            space: LayoutSpace(
                whole: whole, safe: allocation.safe, ground: space.ground.intersection(whole), regions: space.regions))
    }

    /// The size this arrangement asks with its insets around it in a proposal of `width` and `height` - nil where a
    /// side is unbounded - `pages` asking what they leave it; nil where it holds none.
    public func arrangementSize(
        width: Double?, height: Double?,
        measure: (_ view: MountedElement, _ width: Double?, _ height: Double?) -> Size,
        pages: (_ width: Double?, _ height: Double?) -> Size
    ) -> Size? {
        let standing = arrangementBands
        guard !standing.isEmpty else { return nil }
        return SafeAreaInsetArithmetic.size(
            standing.map(\.band), proposal: (width, height), runsUnder: (false, false, false, false),
            band: { index, width, height in measure(standing[index].layer, width, height) }, content: pages)
    }

    /// The insets around this arrangement, the outermost first, each with the side it stands on, whether it shows a view
    /// and how far what it leaves reaches over it, at most its own depth: what a host whose toolkit allocates the bands
    /// itself reads.
    public var arrangementSides: [(inset: MountedElement, side: RoomSide, shows: Bool, overlap: Double)] {
        arrangementBands.map { ($0.inset, $0.band.side, $0.band.shows, $0.band.shows ? max(0, -$0.band.spacing) : 0) }
    }

    /// The same insets as a host draws them, the lowest first: the last written over those inside it, as a view's are.
    /// Design: docs/design/host/layout.md#an-arrangements-insets
    public var arrangementInsetsDrawn: [MountedElement] { arrangementInsets.reversed() }

    /// Whether this page stands past an inset of an arrangement around it at `side`: a bar of the window's there stands
    /// beyond the inset, touches none of the page's rows and shows no edge.
    /// Design: docs/design/host/layout.md#an-arrangements-insets
    public func standsPastAnArrangementsInset(at side: RoomSide) -> Bool {
        arrangementsAround.contains { $0.arrangementSides.contains { $0.shows && $0.side == side } }
    }

    /// The insets around this arrangement with their layers and bands, the outermost first.
    private var arrangementBands: [Standing] {
        arrangementInsets.compactMap { inset in
            inset.band.flatMap { band in inset.insetLayer.map { (inset, $0, band) } }
        }
    }
}
