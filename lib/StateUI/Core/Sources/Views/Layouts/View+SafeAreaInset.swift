// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension View {
    /// Places a view along the top or bottom of this content, measuring it at the width available.
    /// Content stands clear of it by default. A layout ignoring that safe edge reaches underneath;
    /// its ScrollView or ItemsView keeps its first or last rows clear as they scroll under the inset.
    /// Apply this to a page's content. An arrangement stays in place and reports the ignored inset.
    /// What the content says of its page - its title, its phases - stays the page's; the bar says nothing of it.
    ///
    ///     Grid { ScrollView { Text("A long note") } }
    ///         .ignoresSafeArea(.top)
    ///         .safeAreaInset(.top) { Toolbar { Button("Save") { save() } } }
    public func safeAreaInset<Bar: Views>(
        _ edge: ToolbarEdge, @ViewBuilder _ bar: @escaping @MainActor () -> Bar
    ) -> some View {
        wrappingContent("safeAreaInset") {
            InsetContent(content: self, edge: edge, bar: bar)
        }
    }
}

private struct InsetContent<Content: View, Bar: Views>: View {
    @State private var covered = false
    let content: Content
    let edge: ToolbarEdge
    let bar: @MainActor () -> Bar

    var body: some View {
        var grid = Grid {
            content.gridRow(edge == .top ? 1 : 0)
            ZStack {
                Surface().accessibilityPresence(.hidden)
                bar()
                if covered {
                    Surface(Color.gray.opacity(0.5)).height(1)
                        .alignment(vertical: edge == .top ? .bottom : .top)
                        .ignoresInput(true)
                        .accessibilityPresence(.hidden)
                }
            }
            .gridRow(edge == .top ? 0 : 1)
        }
        .rows(edge == .top ? .automatic : .fill, edge == .top ? .fill : .automatic)
        .setValue(GridContract.safeAreaInset, edge)
        .onEvent(GridContract.insetCoveredChanged) { covered = $0 }
        grid.node.wrapsPageContent = true
        return grid
    }
}
