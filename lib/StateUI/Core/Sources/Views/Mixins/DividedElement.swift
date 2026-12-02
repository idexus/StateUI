// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What divides its room into panels the user resizes - a split view, a workspace: the room each divider takes.
///
///     SplitView(.horizontal) {
///         Text("Source")
///         Text("Preview")
///     }
///     .dividerThickness(10)
public protocol DividedElement: PropertyContainer {}

extension DividedElement {
    /// The room each divider takes between neighboring panels in logical units, a divider whose appearance is clear
    /// included: a split view's 6 and a workspace's 8 unless it or its style sets it - the dots' 4, 6 on a phone or a
    /// tablet, and on macOS a workspace's the room the system leaves around its floating sidebar in every look.
    public func dividerThickness(_ value: Double) -> Modified {
        precondition(value.isFinite && value >= 0, "A divider's thickness must be finite and nonnegative.")
        return setValue(DividedElementContract.dividerThickness, value)
    }
}

extension DividedElement {
    /// The standard look drawn inside each divider: the platform's line, a capsule or three dots, each in the accent
    /// under the pointer and while dragged. A drawing given by `divider` stands over it; the platform's line unless set.
    public func dividerStyle(_ value: SplitDividerStyle) -> Modified {
        setValue(DividedElementContract.dividerStyle, value)
    }
}

extension DividedElement where Self: VisualElement {
    /// The room each divider takes from a state: the host follows its value as it moves, and no panel is described
    /// again for it.
    public func dividerThickness(_ state: Binding<Double>) -> Modified {
        twin(DividedElementContract.dividerThickness, by: state)
    }
}
