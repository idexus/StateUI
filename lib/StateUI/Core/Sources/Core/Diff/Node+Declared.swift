// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Node {
    /// Appends `declared` - an inset an arrangement holds, a word on scroll edges, a sheet, a popover - after this
    /// node's children, as a declaration: its path is numbered on the owner it lands on at last
    /// (`numberingDeclarations`), whoever wrote it - a view's body or its caller - and wherever it landed from - a
    /// composed view, an anchor.
    /// Design: docs/design/views/pages.md#what-an-arrangement-declares
    mutating func appendDeclared(_ declared: Node) {
        var declared = declared
        declared.isDeclaration = true
        children.append(declared)
    }

    /// `children` with each declaration on a path of its own: its kind and how many of its kind came before it among
    /// them. Neither a page coming or going, nor a bar's group appearing before it, nor a declaration landing from
    /// the view's body moves it, so it keeps its identity and the state its view holds.
    static func numberingDeclarations(_ children: [Node]) -> [Node] {
        guard children.contains(where: \.isDeclaration) else { return children }
        var counted: [NodeType: UInt64] = [:]
        return children.map { child in
            guard child.isDeclaration else { return child }
            var child = child
            let before = counted[child.type, default: 0]
            counted[child.type] = before + 1
            child.key = PathNumber().appending("declared.\(child.type.name)").appending(before)
            return child
        }
    }
}
