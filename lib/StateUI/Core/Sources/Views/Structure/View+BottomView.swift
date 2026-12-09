// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension View {
    /// A view at the foot of the page, declared where the state it follows
    /// lives: the page's safe area ends above it.
    ///
    ///     Grid { ScrollView { messages } }
    ///         .ignoresSafeArea(.all)
    ///         .bottomView {
    ///             HStack {
    ///                 TextEditor($draft).growsWithText(true)
    ///                 Button("Send") { send() }
    ///             }
    ///         }
    ///
    /// It stands as tall as it lays out, above the keyboard while one shows,
    /// and the page's content stands clear of it; a scroller let under
    /// scrolls under it, its last row stopping clear, and one at its end stays
    /// there as the view grows. Declared around the page - on its stack or its
    /// window's page - it stands on every page shown there that declares
    /// none of its own; the innermost declaration wins. While rows pass under
    /// it, `scrollEdge` says how they show there: as the platform draws it,
    /// cut off on a blur with a line along it, or as they are - what a bar's
    /// `.barScrollEdge(_:)` says of its own.
    ///
    /// - Parameters:
    ///   - scrollEdge: how what scrolls under the view shows at its edge.
    ///   - content: one view - an `if`/`else` is one; put several controls in
    ///     a layout.
    public func bottomView<Content: View>(
        scrollEdge: ScrollEdgeTreatment = .automatic, @ViewBuilder _ content: () -> Content
    ) -> Modified {
        bottomView(content) { $0.setValue(BottomViewContract.scrollEdge, scrollEdge) }
    }

    /// The same, its `scrollEdge` from a state, `$x`: the host sets each new edge as it stands, and no view is
    /// rebuilt for it - a field in the view keeps the keyboard.
    ///
    ///     .bottomView(scrollEdge: $edge) { composer }
    public func bottomView<Content: View>(
        scrollEdge: Binding<ScrollEdgeTreatment>, @ViewBuilder _ content: () -> Content
    ) -> Modified {
        bottomView(content) { $0.twin(BottomViewContract.scrollEdge, by: scrollEdge) }
    }

    /// The view `content` makes, in a layer of its own, its edge as `edge` writes it.
    private func bottomView<Content: View>(_ content: () -> Content, edge: (AnyView) -> AnyView) -> Modified {
        var layer = ZStack().node
        layer.children = [content().node]
        let view = edge(AnyView(node: Node(contract: BottomViewContract.self, children: [layer]))).node
        return modified {
            // After the element's own children; the host finds it by type. The view stands in a layer of its own,
            // which places it as its values say: no layout arranges what a slot holds.
            // Design: docs/design/views/modifiers.md#slot-children
            $0.children.append(view)
        }
    }
}
