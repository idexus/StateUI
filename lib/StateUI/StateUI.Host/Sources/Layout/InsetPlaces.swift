// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Where an inset stands its children in its bounds, the same on every host: its layer along its edge and its
/// content in what the layer leaves - or in the whole room, where the content is another inset or runs under it -
/// with the space an inset standing as its content takes on.
/// Design: docs/design/host/layout.md#an-insets-measured-places
@_spi(Host) public struct InsetPlaces: Equatable {
    /// Where the content stands; nil for an inset holding none - an arrangement's own.
    public let content: Rect?
    /// Where the layer stands: as deep as it measured, no deeper than the room.
    public let layer: Rect
    /// The ground the layer owns.
    public let ground: Rect
    /// The space an inset standing as the content takes on: the whole room, and what this one left safe.
    public let contentSpace: LayoutSpace
}

extension MountedElement {
    /// The size this inset asks in a proposal of `width` and `height` - nil where a side is unbounded: its layer
    /// measured (`measure`) across its side in what the proposal offers, its content in what the layer leaves, but
    /// on a side the content runs under. Nil for any other view.
    public func insetSize(
        width: Double?, height: Double?, standardSpacing: Double,
        measure: (_ view: MountedElement, _ width: Double?, _ height: Double?) -> Size
    ) -> Size? {
        guard let band = band(standardSpacing: standardSpacing) else { return nil }
        let content = insetContentChild
        let ignored = content?.placed?.contentIgnoresSafeArea ?? []
        return SafeAreaInsetArithmetic.size(
            [band], proposal: (width, height),
            runsUnder: SafeAreaArithmetic.under(ignored, direction: content?.placed?.layoutDirection ?? layoutDirection),
            band: { _, width, height in insetLayer.map { measure($0, width, height) } ?? .zero },
            content: { width, height in content.map { measure($0, width, height) } ?? .zero })
    }

    /// Where this inset stands its children in `bounds`, handed `space` by the inset it stands in - its bounds alone,
    /// for none: its layer measured (`measure`) across its side. Nil for any other view.
    public func insetPlaces(
        in bounds: Rect, space: LayoutSpace?, standardSpacing: Double,
        measure: (_ view: MountedElement, _ width: Double?, _ height: Double?) -> Size
    ) -> InsetPlaces? {
        guard let band = band(standardSpacing: standardSpacing) else { return nil }
        let space = space ?? LayoutSpace(whole: bounds, safe: bounds, ground: bounds)
        let layer = insetLayer
        let allocation = SafeAreaInsetArithmetic.allocate(
            [band], whole: space.whole, safe: space.safe, ground: space.ground
        ) { _, across in
            guard let layer else { return 0 }
            let measured = band.side.runsAcross ? measure(layer, across, nil) : measure(layer, nil, across)
            return band.side.runsAcross ? measured.height : measured.width
        }
        let content = insetContentChild?.placed
        let room = content.map { shown in
            shown.type == .safeAreaInset
                ? space.whole
                : allocation.room(ignoring: shown.contentIgnoresSafeArea, direction: shown.layoutDirection)
        }
        let place = allocation.places[0]
        return InsetPlaces(
            content: room, layer: place.layer, ground: place.ground,
            contentSpace: LayoutSpace(
                whole: space.whole, safe: allocation.safe, ground: allocation.ground, regions: space.regions))
    }

    /// The child an inset holds as its content, as written - an anchor standing for it; nil for an inset holding none.
    public var insetContentChild: MountedElement? {
        guard type == .safeAreaInset, wrapsContent else { return nil }
        return children.first { writingOrder[$0.id] == 0 }
    }
}
