// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What every view's modifiers wrote on one of the library's composed views, carried by the view itself.
/// Design: docs/design/views/modifiers.md#one-shape
@MainActor
struct WrittenOnView {
    private var written = Node(type: .composed)

    /// The writing itself, on nobody's node.
    var writing: Node { written.type == .anchor ? written.children.first ?? written : written }

    /// Whether any modifier wrote on the view.
    private(set) var isWritten = false

    /// The placeholder `view`'s body is built under, with everything written on it.
    func node<Shown: View>(of view: Shown) -> Node {
        let made = Node.composed(view, type: typeKey(of: Shown.self), shown: Shown.self) { view.body.node }.composed
        var node = written
        if node.type == .anchor { node.children[0].composed = made } else { node.composed = made }
        return node
    }

    /// `node` with everything written on the view landed on it, as the view's body is when it is built.
    func landed(on node: Node) -> Node {
        node.landing(written)
    }

    /// What a modifier wrote as `property`; nil where none did.
    func value(_ property: PropertyKey) -> MemberValue? {
        (written.type == .anchor ? written.children.first : written)?.properties[property]
    }

    /// Writes one modifier's change, as a `ModifiedContent` does.
    mutating func write<Shown: View>(_ change: (inout Node) -> Void, on shown: Shown.Type) {
        isWritten = true
        written = written.writing(change, flips: Node.flips(shown))
    }
}
