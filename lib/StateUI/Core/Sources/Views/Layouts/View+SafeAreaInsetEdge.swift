// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension View {
    /// Stands `content` along `edge` of this view, which stands clear of it in the rest of its safe area, `spacing`
    /// apart - nothing, overlapping, or absent the platform's own spacing. Several stand from the last written
    /// outward. On a page's content it stands within the page's bars. Around an arrangement it is the arrangement's
    /// own, staying as its pages change, outside its pages and bars where the platform permits - else at the nearest
    /// place that keeps it the arrangement's own, in its order, or left out and said where none does. Write an
    /// arrangement's own modifiers before it: after it stands a view.
    ///
    ///     Grid { ScrollView { notes } }
    ///         .ignoresSafeArea(.vertical)
    ///         .safeAreaInset(edge: .bottom, spacing: 0) { composer }
    public func safeAreaInset<Content: View>(
        edge: SafeAreaEdge, spacing: Double? = nil, @ViewBuilder _ content: () -> Content
    ) -> some View {
        // The layer is StateUI's own: it wears no style of the application's, and stands by a path of its own, so
        // the view it holds taking or giving up an identity moves it nowhere.
        // Design: docs/design/views/pages.md#what-an-arrangement-declares
        var layer = ZStack().style(.platform).node
        layer.key = PathNumber().appending("safeAreaInset.layer")
        layer.children = [content().node]
        var inset = AnyView(node: Node(contract: SafeAreaInsetContract.self, children: [layer]))
            .setValue(SafeAreaInsetContract.edge, edge)
        if let spacing { inset = inset.setValue(SafeAreaInsetContract.spacing, spacing) }
        return standingInset(inset.node)
    }
}
