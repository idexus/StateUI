// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) extension NodeType {
    /// Structural children belonging to the window or its chrome rather than the enclosing layout.
    public static let slotTypes: Set<NodeType> = [
        .toolbarGroup, .titleView, .bottomView, .menuBar, .contextMenu, .buttonMenu, .overlay, .popover, .sheet,
        .controlContent,
    ]
}
