// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The divider properties shared by a split view and its style.
public protocol SplitViewProperties: PropertyContainer {}

extension SplitViewProperties {
    /// The space taken by each divider in logical units, including a divider whose appearance is clear; 6 unless a
    /// split or its style sets it.
    public func dividerThickness(_ value: Double) -> Modified {
        precondition(value.isFinite && value >= 0, "A divider's thickness must be finite and nonnegative.")
        return setValue(SplitViewContract.dividerThickness, value)
    }
}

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
public struct SplitView: Layout, SplitViewProperties {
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
        modified { $0.split = SplitDescription(dividerDrawing: { appearance($0).nodes }, arrangement: $0.split?.arrangement) }
    }

    /// The space each divider takes from a state. The host follows its value as it moves, and no panel is
    /// described again for it.
    public func dividerThickness(_ state: Binding<Double>) -> Modified {
        twin(SplitViewContract.dividerThickness, by: state)
    }
}
