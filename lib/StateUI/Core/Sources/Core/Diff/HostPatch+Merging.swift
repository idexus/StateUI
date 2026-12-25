// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension HostPatch {
    /// Whether this patch says nothing beyond naming the element, so its parent
    /// leaves it out. A changed driven set counts, an emptied one included.
    /// Design: docs/design/core/identity-and-diffing.md#merging-patches
    var isEmpty: Bool {
        !replace
            && !scopedIdentity
            && wrapsContent == nil
            && !parksScopedViews
            && menuKey == nil
            && layoutMotion == nil
            && properties.isEmpty
            && clearedProperties.isEmpty
            && layout == nil
            && events == nil
            && frames == nil
            && driven == nil
            && consumed == nil
            && interaction == nil
            && !children.hasChange
    }

    /// This patch followed by a later one about the same element, as one message.
    /// Design: docs/design/core/identity-and-diffing.md#merging-patches
    func merging(_ later: HostPatch) -> HostPatch {
        // Built again, and complete when it says so.
        if later.replace {
            return later
        }

        var merged = self

        // An element this message brings arrives at its values: no transition, nothing
        // cleared.
        for (prop, value) in later.properties {
            merged.properties[prop] = value
            merged.describedMotions[prop] = fresh ? nil : later.describedMotions[prop]
            merged.clearedProperties.removeAll { $0 == prop }
        }

        // A value taken away carries its transition back where it rests, as it would alone.
        for prop in later.clearedProperties {
            merged.properties[prop] = nil
            merged.describedMotions[prop] = fresh ? nil : later.describedMotions[prop]

            if !fresh, !merged.clearedProperties.contains(prop) {
                merged.clearedProperties.append(prop)
            }
        }

        merged.clearedProperties.sort()

        merged.scopedIdentity = scopedIdentity || later.scopedIdentity
        merged.wrapsContent = later.wrapsContent ?? wrapsContent
        merged.parksScopedViews = parksScopedViews || later.parksScopedViews
        merged.layoutMotion = later.layoutMotion ?? layoutMotion
        merged.menuKey = later.menuKey ?? menuKey
        merged.driven = HostDrivenUpdate.merging(driven, with: later.driven)
        merged.consumed = later.consumed ?? consumed
        merged.layout = later.layout ?? layout
        merged.interaction = later.interaction ?? interaction
        merged.frames = later.frames ?? frames
        merged.events = later.events ?? events
        merged.children = HostChildrenUpdate.merging(children, with: later.children)

        return merged
    }
}

extension HostChildrenUpdate {
    /// Whether this carries any child update; an empty arrangement removes every child.
    var hasChange: Bool {
        switch self {
        case .unchanged:
            false
        case .changed(let patches):
            !patches.isEmpty
        case .arranged:
            true
        }
    }

    /// The child patches, sparse or arranged.
    var patches: [HostPatch] {
        switch self {
        case .unchanged:
            []
        case .changed(let patches), .arranged(let patches):
            patches
        }
    }

    /// The children of two patches about one element: the later list where it is
    /// arranged, each child merged; otherwise the earlier list, the later merged in.
    fileprivate static func merging(
        _ earlier: HostChildrenUpdate,
        with later: HostChildrenUpdate
    ) -> HostChildrenUpdate {
        switch later {
        case .unchanged:
            return earlier

        case .arranged(let laterPatches):
            let earlierPatches = earlier.patches
            return .arranged(laterPatches.map { child in
                if let before = earlierPatches.first(where: { $0.id == child.id }) { return before.merging(child) }
                // A name the earlier arrangement let go and the later brings again is another element: the host may
                // still hold the one that left under it, so it is built anew.
                // Design: docs/design/core/identity-and-diffing.md#an-identity-that-comes-back
                guard case .arranged = earlier, case .named = child.id else { return child }
                var anew = child
                anew.replace = true
                return anew
            })

        case .changed(let laterPatches):
            var merged = earlier.patches

            for child in laterPatches {
                if let at = merged.firstIndex(where: { $0.id == child.id }) {
                    merged[at] = merged[at].merging(child)
                } else {
                    // A sparse list names only children that stand.
                    if case .arranged = earlier {
                        assertionFailure(
                            "a later patch names a child the earlier arrangement has not got")
                    }
                    merged.append(child)
                }
            }

            if case .arranged = earlier {
                return .arranged(merged)
            }

            return .changed(merged)
        }
    }
}
