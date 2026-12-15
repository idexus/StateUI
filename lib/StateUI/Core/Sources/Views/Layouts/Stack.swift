// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Arranges its children in reading order across a row or from top to bottom in a column.
/// Changing the orientation of the same stack keeps its children and their state.
///
///     Stack(compact ? .vertical : .horizontal) {
///         Button("Previous") { previous() }
///         Button("Next") { next() }
///     }
///     .spacing(8)
///
/// A stack takes the room its children need. With `.wraps(true)` it starts another line where
/// the room along its axis ends. Use a `Grid` for rows and columns with shared tracks.
public struct Stack: StackElement, ElementView, PaddingElement {
    /// The node this layout describes.
    public var node: Node

    /// An empty stack along the given axis.
    public init(_ orientation: Orientation) {
        node = Node(contract: StackContract.self)
        node.write(StackContract.orientation, orientation)
    }

    /// A stack along the given axis. Its children are described when the differ reaches it.
    public init<Content: Views>(_ orientation: Orientation, @ViewBuilder content: @escaping () -> Content) {
        self.init(orientation)
        node.producer = { content().nodes }
    }
}
