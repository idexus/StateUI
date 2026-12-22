// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Where the views of an inset chain stand, worked out once from its first inset, the same on every host: each view
/// on its content path in the whole room, each inset's layer at its band's place, and the room the content the author
/// wrote stands in by its own size, margins and alignment.
/// Design: docs/design/host/layout.md#an-inset-chain
@_spi(Host) public struct InsetChainPlaces {
    /// Where each view on the path and each layer stands, in the chain's own coordinates.
    private let frames: [ObjectIdentifier: Rect]
    /// The content the author wrote at the chain's end; nil where it ends in an inset holding none.
    public let content: MountedElement?
    /// The room that content stands in: what the bands leave safe, out to the whole room on each side it runs under.
    public let contentRoom: Rect
    /// Each band's place, the outermost first.
    public let places: [InsetAllocation.Place]
    /// What a scroller filling the content room keeps clear, each band and bar counted once.
    public let clearance: Clearance
    /// The views on the path, its first inset first.
    let path: [MountedElement]

    /// Where the chain stands its views, each told by its identity: two chains standing alike place alike.
    struct Standing: Equatable {
        let frames: [ObjectIdentifier: Rect]
        let content: ObjectIdentifier?
        let contentRoom: Rect
        let clearance: Clearance
    }

    var standing: Standing {
        Standing(frames: frames, content: content.map(ObjectIdentifier.init), contentRoom: contentRoom, clearance: clearance)
    }

    /// Where `element` - a view on the path, or an inset's layer - stands; nil for the content and any other view.
    public func frame(of element: MountedElement) -> Rect? { frames[ObjectIdentifier(element)] }

    /// Where the content stands in its room by its own size, margins and alignment - the single-child arithmetic,
    /// measured (`measure`) as its holder measures it; nil for none, or a content hidden.
    @MainActor
    public func contentFrame(measure: (_ width: Double?, _ height: Double?) -> Size) -> Rect? {
        guard let content, content.bool(.isVisible) != false else { return nil }
        return withoutActuallyEscaping(measure) { measure in
            SingleChildArithmetic.place(
                of: MeasuredChild(values: content.layoutValues, isShown: true, measure: measure), in: contentRoom,
                direction: content.layoutDirection)
        }
    }

    /// The chain's places as a run for `holder`'s children in order, as a holder placing children by a run stands
    /// them: each view on the path and each layer at its frame, the content at its own, any other at none - in
    /// physical rectangles, mirrored by nothing.
    @MainActor
    public func run(of holder: MountedElement, measure: (_ view: MountedElement, _ width: Double?, _ height: Double?) -> Size)
        -> HostPlacements {
        withoutActuallyEscaping(measure) { measure in
            let places = holder.arrangedChildren.enumerated().map { index, child -> HostPlacement in
                let rect = frame(of: child) ?? (child === content ? contentFrame { measure(child, $0, $1) } : nil)
                return HostPlacement(
                    bounds: rect ?? Rect(x: 0, y: 0, width: 0, height: 0), translationX: 0, translationY: 0, rotation: 0,
                    scaleX: 1, scaleY: 1, opacity: rect == nil ? 0 : 1, zIndex: index, shade: HostPlacement.unshaded)
            }
            return HostPlacements(places: places, direction: .leftToRight)
        }
    }

    init(
        frames: [ObjectIdentifier: Rect], content: MountedElement?, contentRoom: Rect, places: [InsetAllocation.Place],
        clearance: Clearance, path: [MountedElement]
    ) {
        (self.frames, self.content, self.contentRoom, self.places, self.clearance, self.path) =
            (frames, content, contentRoom, places, clearance, path)
    }
}

extension MountedElement {
    /// Whether this inset begins its chain: no inset above it holds it as its content, through scopes and anchors.
    public var beginsInsetChain: Bool {
        guard type == .safeAreaInset else { return false }
        var (child, each) = (self, parent)
        while let element = each, element.forwardsContent(to: child) {
            if element.type == .safeAreaInset { return false }
            (child, each) = (element, element.parent)
        }
        return true
    }

    /// The size the chain beginning at this inset asks in a proposal of `width` and `height` - nil where a side is
    /// unbounded: every band measured (`measure`) in what the bands outside it leave across its side, the content in
    /// what they all leave but on the sides it runs under. Nil for any other view.
    public func insetChainSize(
        width: Double?, height: Double?, standardSpacing: Double,
        measure: (_ view: MountedElement, _ width: Double?, _ height: Double?) -> Size
    ) -> Size? {
        guard type == .safeAreaInset else { return nil }
        let path = InsetPath(from: self, standardSpacing: standardSpacing)
        return SafeAreaInsetArithmetic.size(
            path.bands, proposal: (width, height),
            runsUnder: (path.under.contains(.top), path.under.contains(.left), path.under.contains(.bottom),
                        path.under.contains(.right)),
            band: { index, width, height in path.insets[index].insetLayer.map { measure($0, width, height) } ?? .zero },
            content: { width, height in
                // The content asks its own size, its margins with it, and nothing hidden: the single-child arithmetic.
                withoutActuallyEscaping(measure) { measure in
                    let child = path.content.map { content in
                        MeasuredChild(values: content.layoutValues, isShown: content.bool(.isVisible) != false) {
                            measure(content, $0, $1)
                        }
                    }
                    return SingleChildArithmetic.size(of: child, width: width, height: height)
                }
            })
    }

    /// The first inset of the chain whose path this view - an inset, a scope, an anchor - stands on: itself, beginning
    /// one; nil for a view on no chain's path, and for the content at a chain's end.
    public var insetChainHead: MountedElement? {
        guard type == .safeAreaInset || type == .anchor || wrapsContent else { return nil }
        return insetChainReaching
    }

    /// The first inset of the chain whose path reaches this view - a view on it, or the content at its end; nil for
    /// any other: what turns the room this view lays out turns that chain.
    var insetChainReaching: MountedElement? {
        var head: MountedElement? = type == .safeAreaInset ? self : nil
        var (child, each) = (self, parent)
        while let element = each, element.forwardsContent(to: child) {
            if element.type == .safeAreaInset { head = element }
            (child, each) = (element, element.parent)
        }
        return head
    }

    /// Told this view's holder places its children by `chain`: the scroller the chain's content is, or holds alone,
    /// keeps the chain's clearance as its first inset's part; and where the chain stands otherwise than when this
    /// holder last placed by it, every view below this one on the path lays its children out again, its own frame
    /// as it stood. Called by the holder of every view on a chain's path as it places, before it places a child.
    /// Design: docs/design/host/layout.md#a-chains-places-turning
    public func placesChildren(by chain: InsetChainPlaces) {
        let head = insetChainHead
        if head !== self { keepChainClear(on: nil, chain.clearance) }
        head?.keepChainClear(on: chain.content?.pageScroller, chain.clearance)
        guard chainStood != chain.standing else { return }
        chainStood = chain.standing
        for view in chain.path.drop(while: { $0 !== self }).dropFirst() { view.native.layOutAgain() }
    }

    /// Has `scroller` keep `clearance` as this view's part - letting go of the part it kept on a scroller before.
    private func keepChainClear(on scroller: MountedElement?, _ clearance: Clearance) {
        if chainScroller !== scroller {
            chainScroller?.native.insetScroller?.keepLocal(.none, by: mount)
            chainScroller = scroller
        }
        scroller?.native.insetScroller?.keepLocal(clearance, by: mount)
    }

    /// The child this view arranges for the layout item `mount` - past an anchor, as `arrangedChildren` stands it.
    public func arrangedChild(mount: UInt64) -> MountedElement? {
        arrangedChildren.first { $0.mount == mount }
    }

    /// The chain places this view's holder stands its children by in `bounds`: those of the chain whose path it
    /// stands on, worked out from that chain's first inset in the same room - every view on a path stands in its
    /// first inset's whole room; nil off any chain's path.
    public func insetChainToPlaceChildren(
        in bounds: Rect, standardSpacing: Double, measure: (_ view: MountedElement, _ width: Double?, _ height: Double?) -> Size
    ) -> InsetChainPlaces? {
        insetChainHead?.insetChainPlaces(in: bounds, space: nil, standardSpacing: standardSpacing, measure: measure)
    }

    /// Where the views of the chain beginning at this inset stand in `bounds`, handed `space` - the bounds alone, for
    /// none: every band allocated once, each layer measured (`measure`) across its side. Nil for any other view.
    public func insetChainPlaces(
        in bounds: Rect, space: LayoutSpace?, standardSpacing: Double,
        measure: (_ view: MountedElement, _ width: Double?, _ height: Double?) -> Size
    ) -> InsetChainPlaces? {
        guard type == .safeAreaInset else { return nil }
        let space = space ?? LayoutSpace(whole: bounds, safe: bounds, ground: bounds)
        let path = InsetPath(from: self, standardSpacing: standardSpacing)
        let allocation = SafeAreaInsetArithmetic.allocate(
            path.bands, whole: space.whole, safe: space.safe, ground: space.ground
        ) { index, across in
            guard let layer = path.insets[index].insetLayer else { return 0 }
            let side = path.bands[index].side
            let measured = side.runsAcross ? measure(layer, across, nil) : measure(layer, nil, across)
            return side.runsAcross ? measured.height : measured.width
        }
        var frames: [ObjectIdentifier: Rect] = [:]
        for element in path.passed.dropFirst() { frames[ObjectIdentifier(element)] = space.whole }
        for (inset, place) in zip(path.insets, allocation.places) {
            if let layer = inset.insetLayer { frames[ObjectIdentifier(layer)] = place.layer }
        }
        let room = allocation.room(under: path.under)
        return InsetChainPlaces(
            frames: frames, content: path.content, contentRoom: room, places: allocation.places,
            clearance: SafeAreaArithmetic.clearance(room: room, safe: allocation.safe), path: path.passed)
    }
}

/// A child the single-child arithmetic sizes and places by its values and its holder's measure - which, as every
/// layout child's, takes its stated size and leaves its margins to the arithmetic.
@MainActor
private struct MeasuredChild: LayoutChild {
    let values: LayoutValues
    let isShown: Bool
    let measure: (_ width: Double?, _ height: Double?) -> Size

    func size(offered width: Double?) -> Size { size(offered: width, height: nil) }
    func size(offered width: Double?, height: Double?) -> Size { measure(width, height) }
    func firstBaseline(offered width: Double?) -> Double? { nil }
}
