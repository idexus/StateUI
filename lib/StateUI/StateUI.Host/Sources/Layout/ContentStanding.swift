// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Where a room's content stands in its layout space, the same on every host: the insets along its content path,
/// the content in what they leave, and the one clearance its scroller keeps.
/// Design: docs/design/host/layout.md#the-contents-room
@_spi(Host) public struct ContentStanding {
    /// The insets along the content path, the outermost first.
    public let insets: [MountedElement]
    /// Where each of them stands, in the same order: its layer, its ground, what it took.
    public let places: [InsetAllocation.Place]
    /// Where the content stands: what the insets leave safe, reaching out to the whole room on each edge it ignores
    /// the safe area on.
    public let content: Rect
    /// The scroller the content is or holds alone; nil for none.
    public let scroller: MountedElement?
    /// What that scroller keeps clear: the depth of everything it reaches under, each inset and bar counted once.
    public let clearance: Clearance
}

extension MountedElement {
    /// Where this room's content - this element, for no room - stands in `space`: every inset along its content path
    /// allocated once, the outermost first, each as deep as `depth` measures it across its side, its spacing the
    /// platform's `standardSpacing` where it says none.
    public func contentStanding(
        in space: LayoutSpace, standardSpacing: Double, depth: (_ inset: MountedElement, _ across: Double) -> Double
    ) -> ContentStanding {
        var insets: [MountedElement] = []
        var bands: [SafeAreaInsetArithmetic.Band] = []
        var ignored: SafeAreaEdges = []
        var content: MountedElement?
        var held = isRoom ? arrangedChildren.first : self
        while let element = held {
            ignored.formUnion(element.ignoresSafeArea)
            if let band = element.band(standardSpacing: standardSpacing) {
                insets.append(element)
                bands.append(band)
                held = element.wrappedContent
            } else if element.wrapsContent, element.insetEdge == nil {
                held = element.wrappedContent
            } else {
                content = element
                held = nil
            }
        }
        let allocation = SafeAreaInsetArithmetic.allocate(
            bands, whole: space.whole, safe: space.safe, ground: space.ground) { depth(insets[$0], $1) }
        let room = allocation.room(ignoring: ignored, direction: content?.layoutDirection ?? .leftToRight)
        return ContentStanding(
            insets: insets, places: allocation.places, content: room, scroller: content?.pageScroller,
            clearance: SafeAreaArithmetic.clearance(room: room, safe: allocation.safe))
    }

    /// An inset's layer: the child written after its content - its only child, for an arrangement's own inset -
    /// told by where it was written, before an anchor stands for anything; nil for any other view.
    public var insetLayer: MountedElement? {
        guard type == .safeAreaInset else { return nil }
        return wrapsContent ? children.first { writingOrder[$0.id] == 1 } : children.first
    }

    /// This inset's band: its side as its direction lays its edge out, its spacing, and whether its layer shows a
    /// view; nil for any other view.
    private func band(standardSpacing: Double) -> SafeAreaInsetArithmetic.Band? {
        guard type == .safeAreaInset,
              let edge = value(SafeAreaInsetContract.edge.token).flatMap(SafeAreaEdge.init(memberValue:))
        else { return nil }
        let spacing = if case .number(let written)? = value(SafeAreaInsetContract.spacing.token) {
            written
        } else {
            standardSpacing
        }
        let shows = insetLayer?.arrangedChildren.contains { $0.value(.isVisible) != .bool(false) } ?? false
        return SafeAreaInsetArithmetic.Band(side: RoomSide(edge, direction: layoutDirection), spacing: spacing, shows: shows)
    }
}
