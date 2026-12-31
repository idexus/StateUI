// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A view that arranges pages: `NavigationStack`, `TabView` or `SidebarView`. It stands where a page stands and keeps
/// what is written on it its own - an inset among it - so its own modifiers follow in any order. Only these three
/// arrange pages: an element of the application's wearing it takes the same modifiers, and an inset written on it is
/// left out, and said.
public protocol Arrangement: ElementView, BottomBarElement {}

extension Arrangement {
    /// Stands `content` along `edge` of this arrangement as its own, around its pages and staying as they change, so a
    /// field in it keeps the keyboard through a push. It stands outside the arrangement's bars, and under the window's
    /// where the window shows them itself. The last inset written is outermost; each earlier one stands in the safe
    /// area the outer ones leave, `spacing` apart as a view's inset is. What it returns is the arrangement, taking its
    /// own modifiers after it.
    ///
    ///     NavigationStack($path) {
    ///         Home()
    ///     } destination: {
    ///         Detail(item: $0)
    ///     }
    ///     .safeAreaInset(edge: .top) { Announcement() }
    ///     .barBackground(.indigo)
    public func safeAreaInset<Content: View>(
        edge: SafeAreaEdge, spacing: Double = 0, @ViewBuilder _ content: () -> Content
    ) -> Modified {
        // Only an arrangement the library tells by its type holds an inset of its own; another builds nothing.
        // Design: docs/design/views/pages.md#what-an-arrangement-declares
        guard Node.isArrangement(Self.self) == true else {
            complain("safeAreaInset(edge:) on \(Self.self), which arranges no pages, was left out: write it on the "
                + "view it shows.", code: .unsupportedContext)
            return self
        }
        let inset = Node.safeAreaInset(edge: edge, spacing: spacing, content)
        return modified { $0.appendDeclared(inset) }
    }
}
