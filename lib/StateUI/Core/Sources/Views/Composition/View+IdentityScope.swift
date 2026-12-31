// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension View {
    /// Keeps the views identified by `keys` alive as they move between branches of this view.
    /// Each key can appear at one place in the scope. A view first appears when a branch shows it.
    /// While its key stays in the collection, hiding every occurrence keeps the view for its next
    /// appearance. Removing the key and its occurrence ends its life.
    /// A visible view moves from its current place under the destination layout’s motion.
    /// An opening that was hidden appears at its destination.
    /// Put the scope inside a page. An arrangement stays in place and reports the ignored scope.
    /// What the content says of its page - its title, its phases - stays the page's.
    public func identityScope<ID: Hashable>(keeping keys: [ID]) -> some View {
        wrappingContent("identityScope(keeping:)") {
            // Both stacks are StateUI's own: they wear no style of the application's.
            var scope = ZStack { self }.style(.platform)
            scope.node.identityKeys = keys.map { AuthoredIdentity(AnyHashable($0)) }
            // Hidden, and nothing more: a view set aside stands as the scope does, and is told only what its branch had otherwise.
            // Its own key: a stack the content comes to be is another. Design: docs/design/core/identity-and-diffing.md#identity-across-branches
            var hidden = ZStack().style(.platform).isVisible(false).accessibilityPresence(.hiddenWithContents)
            hidden.node.key = PathNumber().appending("identityScope.parking")
            hidden.node.parksScopedViews = true
            scope.node.children.append(hidden.node)
            scope.node.wrapsPageContent = true
            return scope
        }
    }
}
