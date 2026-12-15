// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// How an element's view is drawn over where its layout put it, the same on every host.
/// Design: docs/design/host/tree.md#drawn-over-its-place
extension MountedElement {
    /// The properties that move, turn and scale the view where its layout put it.
    public static let transformProperties: Set<PropertyKey> = [
        .translationX, .translationY, .rotation, .rotationX, .rotationY, .scale, .scaleX, .scaleY, .pivotX, .pivotY,
    ]

    /// What is drawn over the view and read by nothing it holds - its opacity, its drawing, its transform: a frame
    /// moving them alone arranges none of its children.
    /// Design: docs/design/host/tree.md#a-frame-arranges-what-moved
    public static let drawnOverProperties = transformProperties.union([.opacity, .drawing])

    /// How the view is moved, turned and scaled: `scale` multiplies both axes on top of `scaleX` and `scaleY`, and
    /// it turns about its middle where the tree says no pivot.
    public var drawingTransform: HostDrawingTransform {
        let scale = drawn(.scale) ?? 1
        let own = HostDrawingTransform(
            translationX: drawn(.translationX) ?? 0,
            translationY: drawn(.translationY) ?? 0,
            rotation: drawn(.rotation) ?? 0,
            rotationX: drawn(.rotationX) ?? 0,
            rotationY: drawn(.rotationY) ?? 0,
            scaleX: scale * (drawn(.scaleX) ?? 1),
            scaleY: scale * (drawn(.scaleY) ?? 1),
            pivotX: drawn(.pivotX) ?? 0.5,
            pivotY: drawn(.pivotY) ?? 0.5)
        // What the hand does to the view itself is laid over its own transform here where no layout program
        // places it; one that does lays it over the view's place.
        // Design: docs/design/host/interaction.md#a-views-own-press-and-drag
        guard !local.isIdle, programPlacing == nil else { return own }

        let held = local.held ?? .zero
        return own.under(HostDrawingTransform(
            translationX: local.pressed.translation.x + held.x, translationY: local.pressed.translation.y + held.y,
            rotation: local.pressed.rotation, rotationX: 0, rotationY: 0, scaleX: local.pressed.scaleX,
            scaleY: local.pressed.scaleY, pivotX: 0.5, pivotY: 0.5))
    }

    /// The number of `property` the view is drawn with: a shared presentation's, else - while a patch changes it and
    /// has not set it moving - where it stood on the last frame, else its own.
    private func drawn(_ property: PropertyKey) -> Double? {
        presentationValue(property)?.number ?? stoodAt?[property] ?? number(property)
    }

    /// How the view is drawn over its place: its own transform, under the one its layout's program places it with.
    var drawnTransform: HostDrawingTransform {
        placingTransform.map(drawingTransform.under) ?? drawingTransform
    }

    /// The transform its layout's program places the view with, over its own; nil where no program places it.
    var placingTransform: HostDrawingTransform? {
        guard let parent, let run = parent.placements, let index = parent.children.firstIndex(where: { $0 === self }),
              run.places.indices.contains(index)
        else { return nil }
        return run.drawing(of: index)
    }

    /// The properties a layout's own placing is presented under, where the element runs a layout program: its
    /// placements move the children without changing what the layout measures.
    public var ownPlacementProperties: Set<PropertyKey> {
        layoutProgram != nil ? [.area] : []
    }

    /// The places the layout program gives the element's children, one each, standing in its placement direction -
    /// kept as it leaves, the places it last showed; nil where the element runs none.
    /// Design: docs/design/host/tree.md#a-view-kept-as-it-leaves
    public var placements: HostPlacements? {
        guard layoutProgram != nil || (staysDrawn && !programPlaces.isEmpty) else { return nil }
        return HostPlacements(places: programPlaces, direction: placementDirection)
    }

    /// The direction a placement layout's placements and the hand over them stand in: right to left only where the
    /// layout mirrors (`PlacementLayoutContract.mirrorsRightToLeft`) and lays out right to left - as written otherwise.
    /// Design: docs/design/host/layout.md#right-to-left
    public var placementDirection: LayoutDirection {
        value(.mirrorsRightToLeft)?.bool == true ? layoutDirection : .leftToRight
    }
}
