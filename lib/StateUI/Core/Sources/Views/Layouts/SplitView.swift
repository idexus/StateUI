// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Places views along one axis with a divider the user can move between neighboring panels.
///
///     SplitView(.horizontal) {
///         Text("Source").splitLength(.proportional(2))
///         Text("Preview")
///     }
///     .dividerThickness(8)
///
/// The orientation describes the order of the panels: side by side in reading order, or top to bottom.
/// Panels share the available room equally unless their `splitLength(_:)` gives them another length.
public struct SplitView: Layout, DividedElement {
    /// The node this layout describes.
    public var node: Node

    /// An empty split along the given axis.
    public init(_ orientation: Orientation) {
        node = Node(contract: SplitViewContract.self)
        node.write(SplitViewContract.orientation, orientation)
    }

    /// A split holding the views the builder describes, in their logical order.
    public init<Content: Views>(_ orientation: Orientation, @ViewBuilder content: @escaping () -> Content) {
        self.init(orientation)
        node.producer = { content().nodes }
    }

    /// A split holding the views the builder describes, showing the sizes `layout` holds and writing into it those
    /// the user gives - along either axis, the other's kept for when the split turns.
    ///
    ///     @State private var split = SplitViewLayout()
    ///
    ///     SplitView(.horizontal, layout: $split) {
    ///         Text("Source").id("source")
    ///         Text("Preview").id("preview")
    ///     }
    public init<Content: Views>(
        _ orientation: Orientation, layout: Binding<SplitViewLayout>, @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(orientation, content: content)
        node.split = SplitDescription(layout: layout)
    }

    /// Supplies the appearance inside each divider. The split retains the divider's input, focus and accessibility.
    ///
    ///     SplitView(.horizontal) { Text("Before"); Text("After") }
    ///         .divider { divider in
    ///             Capsule().fill(divider.isResizing ? Color(hex: 0x90EE90) : Color.gray)
    ///                 .width(3).height(24)
    ///         }
    ///
    /// The context's orientation is the direction of the divider itself. Its appearance is centered and clipped
    /// to the divider's thickness. Omitting this modifier lets the host draw its standard divider.
    public func divider<Content: Views>(
        @ViewBuilder _ appearance: @escaping @MainActor (SplitDividerContext) -> Content
    ) -> Modified {
        modified {
            $0.split = SplitDescription(
                dividerDrawing: { appearance($0).nodes }, arrangement: $0.split?.arrangement, layout: $0.split?.layout)
        }
    }
}
