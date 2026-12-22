// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Where the views of an inset chain stand, worked out from its first inset, the same on every host: each view on its
/// content path in the whole room, each inset's layer at its band's place, and the content the author wrote in the
/// room left it, by its own size, margins and alignment as its holder lays it out.
/// Design: docs/design/host/layout.md#an-inset-chain
@_spi(Host) public struct InsetChainPlaces {
    /// Where each view on the path, each layer and the content stand, in the chain's own coordinates.
    private let frames: [ObjectIdentifier: Rect]
    /// The content the author wrote at the chain's end; nil where it ends in an inset holding none.
    public let content: MountedElement?
    /// The room that content stands in: what the bands leave safe, out to the whole room on each side it runs under.
    public let contentRoom: Rect
    /// Each band's place, the outermost first.
    public let places: [InsetAllocation.Place]
    /// What a scroller the content is, or holds alone, keeps clear where it stands in the content's room: each band
    /// and bar counted once, by what of it covers that window of the scroller.
    public let clearance: Clearance
    /// The surfaces over each edge of that window - the room's bars, each band from its ground to its layer - as far
    /// in from the window's edge as they stand, the outermost first.
    let edges: [RoomSide: [EdgeSurface]]
    /// The views on the path, its first inset first.
    let path: [MountedElement]

    /// The sides something stands over the room on - a band, a bar - and those of them the content runs under.
    let covered: Set<RoomSide>
    let under: Set<RoomSide>

    /// Where the chain stands its views, each told by its identity: two chains standing alike place alike.
    struct Standing: Equatable {
        let frames: [ObjectIdentifier: Rect]
        let content: ObjectIdentifier?
        let contentRoom: Rect
        let clearance: Clearance
        let edges: [RoomSide: [EdgeSurface]]
        let covered: Set<RoomSide>
        let under: Set<RoomSide>
    }

    var standing: Standing {
        Standing(
            frames: frames, content: content.map(ObjectIdentifier.init), contentRoom: contentRoom, clearance: clearance,
            edges: edges, covered: covered, under: under)
    }

    /// Where `element` - a view on the path, an inset's layer, or the content - stands; nil for a content hidden and
    /// any other view.
    public func frame(of element: MountedElement) -> Rect? { frames[ObjectIdentifier(element)] }

    init(
        frames: [ObjectIdentifier: Rect], content: MountedElement?, contentRoom: Rect, places: [InsetAllocation.Place],
        clearance: Clearance, edges: [RoomSide: [EdgeSurface]], path: [MountedElement], covered: Set<RoomSide>,
        under: Set<RoomSide>
    ) {
        (self.frames, self.content, self.contentRoom, self.places, self.clearance, self.path) =
            (frames, content, contentRoom, places, clearance, path)
        (self.edges, self.covered, self.under) = (edges, covered, under)
    }
}
