// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What an element tells the layouts its children travel in.
/// Design: docs/design/host/motion.md#layout-motion
extension MountedElement {
    /// Hands the element's layout what its children travel under, and tells it a change reached it: its next
    /// arrangement moves them as a patch's does.
    public func configureLayoutMotion() {
        guard let places = native.travelingPlaces else { return }
        places.travelingLayouts = tree?.travelingLayouts
        places.layoutMotion = layoutMotion
        places.patchArrived()
    }

    private static let widths: Set<PropertyKey> = [VisualElementContract.width.token, SpacerContract.preferredWidth.token]
    private static let heights: Set<PropertyKey> = [VisualElementContract.height.token, SpacerContract.preferredHeight.token]

    /// Tells every layout around the element how far the sizes among `changed` moved by themselves on a frame - under a
    /// hand, on their own way - since the element was last placed: what stands around goes with them, a patch or none, up
    /// to a layout stating that side itself.
    /// Design: docs/design/host/motion.md#layout-motion
    func carryLayouts(_ changed: Set<PropertyKey>) {
        guard let placed = tree?.travelingLayouts.placed(mount)?.place else { return }
        func moved(_ sides: Set<PropertyKey>, from placed: Double) -> Double {
            changed.intersection(sides).compactMap(number).map { abs($0 - placed) }.max() ?? 0
        }
        var moved = Size(width: moved(Self.widths, from: placed.width), height: moved(Self.heights, from: placed.height))
        var each = parent
        while let holder = each, moved != .zero, holder.type != .itemsView {
            holder.native.travelingPlaces?.carry(moved, by: mount)
            if holder.value(VisualElementContract.width.token) != nil { moved.width = 0 }
            if holder.value(VisualElementContract.height.token) != nil { moved.height = 0 }
            each = holder.parent
        }
    }
}
