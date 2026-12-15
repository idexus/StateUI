// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Lays its children one over another, each in the whole room or in the area it names.
///
///     ZStack {
///         Rectangle()
///             .fill(.cornflowerBlue)
///
///         Text("Bottom right")
///             .horizontalAlignment(.end)
///             .verticalAlignment(.end)
///
///         Text("Right half")
///             .area(.proportional(Rect(x: 0.5, y: 0, width: 0.5, height: 1)))
///     }
///     .height(160)
///
/// A child stands in its area by its own `horizontalAlignment` and
/// `verticalAlignment`, as in any layout, and fills it unless it says
/// otherwise. A later child is drawn over an earlier one; `zIndex` reorders
/// them without moving anything.
public struct ZStack: LayoutElement, ElementView, PaddingElement {
    /// The node this control describes.
    public var node: Node

    /// An overlay layout with no children.
    public init() {
        node = Node(contract: ZStackContract.self)
    }

    /// A stack of the layers the closure describes, the first at the back.
    public init<Content: Views>(@ViewBuilder content: @escaping () -> Content) {
        node = Node(contract: ZStackContract.self)
        node.producer = { content().nodes }
    }
}
