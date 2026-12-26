// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Keeps a toolkit's viewport for the life of each mounted pane, including its exit.
@_spi(Host) @MainActor public final class SplitViewports<Pane: AnyObject> {
    private var panes: [UInt64: Pane] = [:]

    /// Where the native viewports and divider hit areas stand in the split's document.
    public private(set) var frames: [Rect?] = []
    /// The size of the native document.
    public private(set) var extent = Size.zero
    /// Whether the divider follows the user's hand directly.
    public private(set) var underHand = false

    /// An empty set of native viewports.
    public init() {}

    /// The existing viewport for a mount, including one still presenting an exit.
    public subscript(mount: UInt64) -> Pane? { panes[mount] }

    /// The mounted pane's existing viewport, creating it on its first arrangement.
    public func pane(for mount: UInt64, make: () -> Pane) -> Pane {
        if let pane = panes[mount] { return pane }
        let pane = make()
        panes[mount] = pane
        return pane
    }

    /// Releases viewports that have finished leaving.
    public func keep(mounts: [UInt64], exiting: [UInt64]) {
        let held = Set(mounts + exiting)
        panes = panes.filter { held.contains($0.key) }
    }

    /// Splits a panel's frame into a clipped viewport and scrollable content; a pane the arrangement leaves out, and one
    /// shut to nothing, is handed nil and stands hidden, so what it holds keeps no keyboard. A divider receives its hit frame. Returns whether the document needs to be placed
    /// again.
    public func present(
        frames: [Rect?], from split: SplitPresentation, mounts: [UInt64],
        pane: (Pane, SplitPanePlacement?) -> Void, divider: (Int) -> Void
    ) -> Bool {
        var places = frames
        for (index, mount) in mounts.enumerated() where frames.indices.contains(index) {
            if let viewport = panes[mount] {
                guard let frame = frames[index], let slot = split.slots[index] else {
                    pane(viewport, nil)
                    continue
                }
                let visible = SplitPanePlacement.viewport(in: slot, showing: frame)
                pane(viewport, split.shuts(at: index) ? nil : SplitPanePlacement(slot: visible, child: frame))
                places[index] = visible
            } else {
                divider(index)
            }
        }
        guard self.frames != places || extent != split.extent || underHand != split.isResizing else { return false }
        self.frames = places
        extent = split.extent
        underHand = split.isResizing
        return true
    }

    /// Stands each pane and divider where the last `present` put it, by its index in `mounts`, through `place`; the
    /// place of a pane it left out stops, and takes its next place at once.
    /// Design: docs/design/host/layout.md#resizable-splits
    public func arrange(mounts: [UInt64], in places: TravelingPlaces, place: (Int, Rect) -> Void) {
        for (index, mount) in mounts.enumerated() where frames.indices.contains(index) {
            if let frame = frames[index] { place(index, frame) } else { places.hide(mount: mount) }
        }
    }
}
