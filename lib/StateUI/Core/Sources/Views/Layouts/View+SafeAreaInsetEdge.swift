// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension View {
    /// Stands `content` along `edge` of this view, which stands clear of it in the rest of its safe area. The last
    /// inset written is outermost; each earlier one stands in the safe area the outer ones leave. Positive `spacing`
    /// leaves a gap, zero joins the surfaces, and less than nothing lets the view overlap the inset up to its depth;
    /// with none the platform chooses it. On a page's content it stands within the page's bars, and what follows it
    /// is a new view, taking a view's modifiers. Around a view whose body builds an arrangement of pages it is the
    /// arrangement's own, as `PageArrangement`'s inset is.
    ///
    ///     Grid { ScrollView { notes } }
    ///         .ignoresSafeArea(.vertical)
    ///         .safeAreaInset(edge: .bottom, spacing: 0) { composer }
    public func safeAreaInset<Content: View>(
        edge: SafeAreaEdge, spacing: Double? = nil, @ViewBuilder _ content: () -> Content
    ) -> some View {
        standingInset(Node.safeAreaInset(edge: edge, spacing: spacing, content))
    }
}

extension Node {
    /// An inset along `edge`, `spacing` apart, holding the layer `content` builds - built once, whichever way it
    /// stands: around a view or as an arrangement's own.
    @MainActor
    static func safeAreaInset<Content: View>(
        edge: SafeAreaEdge, spacing: Double?, _ content: () -> Content
    ) -> Node {
        // The layer is StateUI's own: it wears no style of the application's, and stands by a path of its own, so
        // the view it holds taking or giving up an identity moves it nowhere.
        // Design: docs/design/views/pages.md#what-an-arrangement-declares
        var layer = ZStack().style(.platform).node
        layer.key = PathNumber().appending("safeAreaInset.layer")
        layer.children = [content().node]
        var inset = AnyView(node: Node(contract: SafeAreaInsetContract.self, children: [layer]))
            .setValue(SafeAreaInsetContract.edge, edge)
        if let spacing { inset = inset.setValue(SafeAreaInsetContract.spacing, spacing) }
        return inset.node
    }
}
