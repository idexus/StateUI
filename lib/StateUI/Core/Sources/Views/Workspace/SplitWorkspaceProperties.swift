// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a workspace and a style for it may set of its panels' arrangement.
public protocol SplitWorkspaceProperties: PropertyContainer {}

extension SplitWorkspaceProperties {
    /// The room between each panel's header and its content, in logical units; nought unless set, the header then
    /// standing right on the content.
    ///
    ///     SplitWorkspace($layout) { tab in SplitTab(tab.item.title) { Text(tab.item.title) } }
    ///         .headerSpacing(4)
    public func headerSpacing(_ value: Double) -> Modified {
        precondition(value.isFinite && value >= 0, "A header's spacing must be finite and nonnegative.")
        return setValue(SplitWorkspaceContract.headerSpacing, value)
    }
}

extension SplitWorkspaceProperties where Self: VisualElement {
    /// The room between each panel's header and its content from a state: the host follows a change, describing
    /// no panel again.
    public func headerSpacing(_ state: Binding<Double>) -> Modified {
        twin(SplitWorkspaceContract.headerSpacing, by: state)
    }
}
