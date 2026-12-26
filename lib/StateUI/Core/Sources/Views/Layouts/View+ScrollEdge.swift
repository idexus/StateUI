// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension View {
    /// How rows scrolling past `edges` of this view's room show where a bar or an inset stands over them: the
    /// nearest view naming an edge says it, by the last word on it: `.automatic` unless said - the platform's own, and where it draws none a
    /// blur that shows only while something passes under - `.hard`, the rows cut off on every platform, or `.none`.
    ///
    ///     ScrollView { rows }.scrollEdge(.hard, at: .top)
    public func scrollEdge(_ look: ScrollEdgeLook, at edges: SafeAreaEdges = .vertical) -> Modified {
        declaringScrollEdge(at: edges) { $0.setValue(ScrollEdgeContract.look, look) }
    }

    /// The same, its look from a state, `$x`: the host shows each new one as it stands, and no view is rebuilt.
    ///
    ///     .scrollEdge($edge)
    public func scrollEdge(_ state: Binding<ScrollEdgeLook>, at edges: SafeAreaEdges = .vertical) -> Modified {
        declaringScrollEdge(at: edges) { $0.twin(ScrollEdgeContract.look, by: state) }
    }

    /// The view with a word on `edges`, its look as `look` writes it, held after its children.
    private func declaringScrollEdge(at edges: SafeAreaEdges, _ look: (AnyView) -> AnyView) -> Modified {
        let word = look(AnyView(node: Node(contract: ScrollEdgeContract.self))
            .setValue(ScrollEdgeContract.edges, edges)).node
        return modified { $0.appendDeclared(word) }
    }
}
