// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Node {
    /// The order a control's slots stand in after its own children, whatever order their modifiers were written in.
    private static let slotOrder: [NodeType] = [.controlContent, .buttonMenu, .contextMenu]

    /// Stands `slot` among the node's children in place of one of its type, at its place in the slots' one order.
    /// Design: docs/design/views/modifiers.md#slot-children
    mutating func stand(slot: Node) {
        children.removeAll { $0.type == slot.type }
        let place = Self.slotOrder.firstIndex(of: slot.type) ?? Self.slotOrder.count
        let later = children.firstIndex { child in
            Self.slotOrder.firstIndex(of: child.type).map { $0 > place } ?? false
        }
        children.insert(slot, at: later ?? children.count)
    }
}
