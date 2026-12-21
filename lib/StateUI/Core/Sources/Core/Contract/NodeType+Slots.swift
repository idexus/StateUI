// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) extension NodeType {
    /// Structural children belonging to the window or its chrome rather than the enclosing layout.
    public static let slotTypes: Set<NodeType> = [
        .toolbarGroup, .bottomView, .menuBar, .contextMenu, .buttonMenu, .overlay, .popover, .sheet,
        .controlContent, .scrollEdge,
    ]

    /// What an arrangement of pages holds apart from its pages: the slots, and the insets standing around it.
    /// Design: docs/design/views/pages.md#what-an-arrangement-declares
    public static let arrangementSlotTypes: Set<NodeType> = slotTypes.union([.safeAreaInset])
}
