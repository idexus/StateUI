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

    /// Where `element` - a view on the path, or an inset's layer - stands; nil for the content and any other view.
    public func frame(of element: MountedElement) -> Rect? { frames[ObjectIdentifier(element)] }

    init(
        frames: [ObjectIdentifier: Rect], content: MountedElement?, contentRoom: Rect, places: [InsetAllocation.Place],
        clearance: Clearance
    ) {
        (self.frames, self.content, self.contentRoom, self.places, self.clearance) =
            (frames, content, contentRoom, places, clearance)
    }
}

extension MountedElement {
    /// Whether this inset begins its chain: no inset above it holds it as its content, through scopes and anchors.
    public var beginsInsetChain: Bool {
        guard type == .safeAreaInset else { return false }
        var (child, each) = (self, parent)
        while let element = each {
            if element.type == .anchor {
                (child, each) = (element, element.parent)
            } else if element.wrapsContent, element.children.first(where: { element.writingOrder[$0.id] == 0 }) === child {
                if element.type == .safeAreaInset { return false }
                (child, each) = (element, element.parent)
            } else {
                return true
            }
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
            content: { width, height in path.content.map { measure($0, width, height) } ?? .zero })
    }

    /// Stands the chain beginning at this inset in `bounds`: its places worked out (`insetChainPlaces`) and kept on
    /// every view on its path, which a holder lower on the path places its children by. Nil where this view begins
    /// no chain.
    public func standInsetChain(
        in bounds: Rect, space: LayoutSpace?, standardSpacing: Double,
        measure: (_ view: MountedElement, _ width: Double?, _ height: Double?) -> Size
    ) -> InsetChainPlaces? {
        guard beginsInsetChain,
              let places = insetChainPlaces(in: bounds, space: space, standardSpacing: standardSpacing, measure: measure)
        else { return nil }
        for element in InsetPath(from: self, standardSpacing: standardSpacing).passed { element.insetChain = places }
        return places
    }

    /// The chain places this element's holder stands its children by: its own, beginning its chain, else those its
    /// chain's first inset kept on it - nil off any chain's path.
    public func insetChainToPlaceChildren(
        in bounds: Rect, standardSpacing: Double, measure: (_ view: MountedElement, _ width: Double?, _ height: Double?) -> Size
    ) -> InsetChainPlaces? {
        if beginsInsetChain {
            return standInsetChain(in: bounds, space: nil, standardSpacing: standardSpacing, measure: measure)
        }
        guard let chain = insetChain, chain.frame(of: self) != nil else { return nil }
        return chain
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
            clearance: SafeAreaArithmetic.clearance(room: room, safe: allocation.safe))
    }
}
