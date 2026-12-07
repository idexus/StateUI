// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Node {
    /// Reads, as this node is described, the states its children are shown by where their own contract cannot be:
    /// a menu's entry, a bar's item or its group, made in another context from a view written `.isVisible($x)`. A
    /// child the state hides is left out of the node's children, so the hosts are handed the holder as if written
    /// without it, and a write describes the holder alone again.
    /// Design: docs/design/views/builders.md#a-view-shown-by-a-state-in-another-context
    mutating func readsWhatItsChildrenShow() {
        let key = VisualElementContract.isVisible.token
        var shown: [(index: Int, attachment: StateAttachment, current: () -> CarriedForm)] = []
        for index in children.indices {
            // Its own contract decides: a node of none is left as it stands.
            guard let attachment = children[index].driven[key], let current = attachment.current,
                  let contract = children[index].contract,
                  !contract.worn.contains(where: { ObjectIdentifier($0) == ObjectIdentifier(VisualElementContract.self) })
            else { continue }
            children[index].driven[key] = nil
            shown.append((index, attachment, current))
        }
        guard !shown.isEmpty else { return }
        readsWhenDescribed(writing: nil) { holder in
            for child in shown.reversed() where child.current().memberValue(as: child.attachment.laneKind) == .bool(false) {
                holder.children.remove(at: child.index)
            }
        }
    }
}
