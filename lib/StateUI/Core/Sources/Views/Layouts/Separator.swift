// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A line across a stack or between a menu's entries, grouping what stands before it apart from what stands after.
///
///     VStack {
///         Text("Inbox")
///         Separator()
///         Text("Archive")
///     }
///
///     Menu("File") {
///         MenuItem("New").onClicked { create() }
///         Separator()
///         MenuItem("Close").onClicked { close() }
///     }
///
/// In a stack the line runs across the stack's axis, as thick as the platform draws one, and takes what a view
/// takes. In a menu it is the platform's own separator: it keeps its `.id(_:)`, so it stays matched to itself as
/// the entries around it come and go, and nothing else written on it reaches the menu.
///
/// Design: docs/design/host/layout.md#a-separator-in-a-stack
public struct Separator: ElementView {
    /// The node this separator describes.
    public var node: Node

    /// A line.
    public init() {
        node = Node(contract: SeparatorContract.self)
    }
}
