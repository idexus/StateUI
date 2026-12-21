// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Node {
    /// Appends `declared` - an inset an arrangement holds, a word on scroll edges - after this node's children, on a
    /// path of its own: its kind and how many of its kind came before it. Neither a page coming or going nor a bar's
    /// group appearing before it moves it, so it keeps its identity and the state its view holds.
    /// Design: docs/design/views/pages.md#what-an-arrangement-declares
    mutating func appendDeclared(_ declared: Node) {
        var declared = declared
        let before = children.count { $0.type == declared.type }
        declared.key = PathNumber().appending("declared.\(declared.type.name)").appending(UInt64(before))
        children.append(declared)
    }
}
