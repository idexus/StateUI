// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The handles the tree wears, kept true as it changes: an element described pins the handles written on it and
// takes off those it wore before; one that leaves takes off its own. A handle is nobody's state and no walk
// restamps it, so every way an element stops wearing one ends here.
// Design: docs/design/core/acts.md#pins-follow-the-tree

extension Differ {
    /// The element owning `runs`, standing where the walk is, wears the handle its parent `written` on it, those
    /// written on the views `inside` it - each the root of the view outside it - and its `own`: each is pinned on
    /// it, with the `items` a list described now answers for, and those `before` - the element as it stood - wore
    /// and it wears no more, or wore as another element, are taken off. An element no handle touches allocates
    /// nothing.
    func pin(
        _ written: ControlAddress?, _ own: ControlAddress?, inside: ArraySlice<BuiltView> = [], on runs: ElementRuns,
        type: NodeType, items: ((Any) -> [String])? = nil, insteadOf before: RenderedNode?
    ) {
        let wears = written != nil || own != nil || inside.contains { $0.placeholder.control != nil }
        guard wears || before?.wearsHandles == true else { return }

        var now: [ControlAddress] = []
        for handle in [written, own] + inside.map(\.placeholder.control) {
            guard let handle, !now.contains(where: { $0 === handle }) else { continue }
            now.append(handle)
        }
        if let before {
            for worn in before.handles where before.runs !== runs || !now.contains(where: { $0 === worn }) {
                worn.unpin(from: before.runs)
                repinned.append(worn)
            }
        }
        for handle in now {
            handle.pin(on: runs, at: standing, type: type, items: items)
            repinned.append(handle)
        }
    }

    /// An element that left wears nothing.
    func unpin(_ node: RenderedNode) {
        guard node.wearsHandles else { return }
        for worn in node.handles {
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

extension RenderedNode {
    /// Whether any handle is pinned on the element: the one its parent wrote on it, one on a view inside it, or
    /// its own.
    var wearsHandles: Bool {
        placeholder?.control != nil || ownControl != nil
            || views.dropFirst().contains { $0.placeholder.control != nil }
    }

    /// The handles pinned on the element, each once.
    var handles: [ControlAddress] {
        var worn: [ControlAddress] = []
        for handle in [placeholder?.control, ownControl] + views.dropFirst().map(\.placeholder.control) {
            guard let handle, !worn.contains(where: { $0 === handle }) else { continue }
            worn.append(handle)
        }
        return worn
    }
}
