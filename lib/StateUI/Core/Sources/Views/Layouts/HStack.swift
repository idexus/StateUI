// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Stacks its children in reading order - right to left where the writing runs that way - each as wide as it asks
/// to be.
///
///     HStack {
///         Image("nav_home.png")
///         Text("Home")
///     }
///     .spacing(8)
///
/// A stack takes as much room as its children need, on one line; `.wraps(true)`
/// goes on onto further lines where its room ends. Use a `Grid` when children
/// must divide a known width into rows and columns.
public struct HStack: Stack, HStackProperties {
    /// The node this control describes.
    public var node: Node

    /// An empty stack, suitable as a `Style<HStack>` target.
    public init() {
        node = Node(contract: HStackContract.self)
    }

    /// A row of whatever the closure describes, in the order written.
    /// The closure is kept and run when the differ describes the stack.
    public init<Content: Views>(@ViewBuilder content: @escaping () -> Content) {
        node = Node(contract: HStackContract.self)
        node.producer = { content().nodes }
    }
}
