// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The handles the tree wears, kept true as it changes: an element described pins the handles written on it and
// takes off those it wore before; one that leaves takes off its own. A handle is nobody's state and no walk
// restamps it, so every way an element stops wearing one ends here.
// Design: docs/design/core/acts.md#pins-follow-the-tree

extension Differ {
    /// The element owning `runs`, standing where the walk is, wears the handle its parent `written` on it and the
    /// one on its `content`'s root: each is pinned on it, and those `before` - the element as it stood - wore and
    /// it wears no more, or wore as another element, are taken off. An element no handle touches costs four reads.
    func pin(
        _ written: ControlAddress?, _ content: ControlAddress?, on runs: ElementRuns, type: NodeType,
        insteadOf before: RenderedNode?
    ) {
        let wore = (before?.placeholder?.control, before?.contentControl)
        guard written != nil || content != nil || wore.0 != nil || wore.1 != nil else { return }

        if let before {
            for worn in [wore.0, wore.1] {
                guard let worn, before.runs !== runs || (worn !== written && worn !== content) else { continue }
                worn.unpin(from: before.runs)
                repinned.append(worn)
            }
        }
        for handle in [written, content] {
            guard let handle else { continue }
            handle.pin(on: runs, at: standing, type: type)
            repinned.append(handle)
        }
    }

    /// An element that left wears nothing.
    func unpin(_ node: RenderedNode) {
        for worn in [node.placeholder?.control, node.contentControl] {
            guard let worn else { continue }
            worn.unpin(from: node.runs)
            repinned.append(worn)
        }
    }

    /// Once the walk is done, each handle it moved says where it stands on several views.
    func settleControls() {
        let moved = repinned
        repinned = []
        var settled = Set<ObjectIdentifier>()

        for handle in moved where settled.insert(ObjectIdentifier(handle)).inserted {
            handle.settle()
        }
    }
}
