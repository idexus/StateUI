// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The arrangements are listed once, by their contracts; the core and every host read the node types made from it.
// Design: docs/design/views/pages.md#an-arrangement-is-a-view

@_spi(Host) extension NodeType {
    /// The arrangements of pages - a stack, tabs, a sidebar view - which stand where a page stands and keep their
    /// slots apart from their pages.
    public static let arrangements: Set<NodeType> = Set(arrangementContracts.map { $0.nodeType })
}

extension NodeType {
    /// The arrangements' contracts: the one list of them.
    static let arrangementContracts: [any ElementContract.Type] = [
        NavigationStackContract.self, TabViewContract.self, SidebarViewContract.self,
    ]

    /// Where a page stands: in a window, among an arrangement's pages, and in a sheet.
    static let pagePositions: Set<NodeType> = arrangements.union([WindowContract.nodeType, SheetContract.nodeType])
}
