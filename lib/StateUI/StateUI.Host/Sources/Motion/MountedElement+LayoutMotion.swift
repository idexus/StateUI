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

    /// Tells every layout around the element how far the sizes among `changed` moved by themselves on a frame - under a
    /// hand, on their own way - since the element was last placed: what stands around goes with them, a patch or none, up
    /// to a layout stating that side itself.
    /// Design: docs/design/host/motion.md#layout-motion
    func carryLayouts(_ changed: Set<PropertyKey>) {
        typealias Bounds = VisualElementContract
        let widths: Set<PropertyKey> = [Bounds.width.token, SpacerContract.preferredWidth.token]
        let heights: Set<PropertyKey> = [Bounds.height.token, SpacerContract.preferredHeight.token]
        var sides: MotionLanes = []
        if !changed.isDisjoint(with: widths) { sides.insert(.width) }
        if !changed.isDisjoint(with: heights) { sides.insert(.height) }
        guard !sides.isEmpty, let placed = tree?.travelingLayouts.placed(mount)?.place else { return }

        let distance = Size(
            width: moved(widths, among: changed, from: placed.width,
                         within: (Bounds.minimumWidth.token, Bounds.maximumWidth.token)),
            height: moved(heights, among: changed, from: placed.height,
                          within: (Bounds.minimumHeight.token, Bounds.maximumHeight.token)))
        let window = enclosing(type: .window)?.mount ?? 0
        var each = parent
        while let holder = each, !sides.isEmpty, holder.type != .itemsView {
            holder.native.travelingPlaces?.carry(distance, along: sides, by: mount, in: window)
            if holder.value(Bounds.width.token) != nil { sides.remove(.width) }
            if holder.value(Bounds.height.token) != nil { sides.remove(.height) }
            each = holder.parent
        }
    }

    /// How far one of `sizes` among `changed` now stands from the side `placed`, held to its least and its most.
    private func moved(
        _ sizes: Set<PropertyKey>, among changed: Set<PropertyKey>, from placed: Double,
        within bounds: (least: PropertyKey, most: PropertyKey)
    ) -> Double {
        changed.intersection(sizes).compactMap(number).map { size in
            abs(max(number(bounds.least) ?? 0, min(size, number(bounds.most) ?? .infinity)) - placed)
        }.max() ?? 0
    }
}
