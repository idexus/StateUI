// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A node as modifiers write it, on no view: a page's values, or what one modifier writes with several - the two
/// axes of a pair - before it lands on its view.
struct NodeWriter: PropertyContainer {
    var node: Node

    func modified(_ change: (inout Node) -> Void) -> NodeWriter {
        var copy = self
        change(&copy.node)
        return copy
    }
}

extension PropertyContainer {
    /// One modifier writing what `write` writes with the modifiers it calls, as they would one after another.
    func writing(_ write: (NodeWriter) -> NodeWriter) -> Modified {
        modified { $0 = write(NodeWriter(node: $0)).node }
    }
}
