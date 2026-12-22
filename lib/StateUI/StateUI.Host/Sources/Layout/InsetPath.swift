// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The views a content path passes from where it starts to the content the author wrote, the same on every host:
/// each inset with its band, each scope and anchor standing for what it holds, and the sides the content runs under -
/// each edge resolved by the direction of the view saying it.
/// Design: docs/design/host/layout.md#an-inset-chain
@MainActor struct InsetPath {
    /// Every view on the way, the start first, the content's holder last.
    var passed: [MountedElement] = []
    /// The insets on the way, the outermost first, and their bands in the same order.
    var insets: [MountedElement] = []
    var bands: [SafeAreaInsetArithmetic.Band] = []
    /// The content the author wrote at its end; nil where the way ends in an inset holding none.
    var content: MountedElement?
    /// The physical sides the content runs under.
    var under: Set<RoomSide> = []

    /// The path from `start`.
    init(from start: MountedElement?) {
        var held = start
        while let element = held {
            for edge in [SafeAreaEdges.top, .start, .bottom, .end] where element.ignoresSafeArea.contains(edge) {
                if let side = RoomSide(edge, direction: element.layoutDirection) { under.insert(side) }
            }
            if element.type == .anchor {
                passed.append(element)
                held = element.arrangedChildren.first
            } else if let band = element.band {
                passed.append(element)
                insets.append(element)
                bands.append(band)
                held = element.insetContentChild
            } else if element.wrapsContent {
                passed.append(element)
                held = element.children.first { element.writingOrder[$0.id] == 0 }
            } else {
                content = element
                held = nil
            }
        }
    }
}

extension MountedElement {
    /// Whether this view hands its content path on to `child`: an anchor to what it holds, and a view wrapping its
    /// content - an inset, a scope - to its content. The one rule the path follows down and its first inset is found
    /// by up.
    func forwardsContent(to child: MountedElement) -> Bool {
        type == .anchor || wrapsContent && children.first { writingOrder[$0.id] == 0 } === child
    }

    /// The child an inset holds as its content, as written - an anchor standing for it; nil for an inset holding none.
    public var insetContentChild: MountedElement? {
        guard type == .safeAreaInset, wrapsContent else { return nil }
        return children.first { writingOrder[$0.id] == 0 }
    }

    /// An inset's layer: the child written after its content - its only child, for an arrangement's own inset -
    /// told by where it was written, before an anchor stands for anything; nil for any other view.
    public var insetLayer: MountedElement? {
        guard type == .safeAreaInset else { return nil }
        return wrapsContent ? children.first { writingOrder[$0.id] == 1 } : children.first
    }

    /// This inset's band: its side as its direction lays its edge out, its spacing, and whether its layer shows a
    /// view; nil for any other view.
    var band: SafeAreaInsetArithmetic.Band? {
        guard type == .safeAreaInset,
              let edge = value(SafeAreaInsetContract.edge.token).flatMap(SafeAreaEdge.init(memberValue:))
        else { return nil }
        let spacing = value(SafeAreaInsetContract.spacing.token)?.number ?? 0
        let shows = insetLayer?.arrangedChildren.contains { $0.value(.isVisible) != .bool(false) } ?? false
        return SafeAreaInsetArithmetic.Band(side: RoomSide(edge, direction: layoutDirection), spacing: spacing, shows: shows)
    }
}
