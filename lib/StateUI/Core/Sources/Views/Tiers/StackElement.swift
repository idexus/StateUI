// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The placement properties shared by a stack and its style.
public protocol StackProperties: LayoutProperties {}

/// A layout that places consecutive children along one axis.
public protocol StackElement: LayoutElement, StackProperties {}

extension StackProperties {
    /// The gap between children. Wrapped lines use this gap too unless `lineSpacing` gives them their own.
    public func spacing(_ value: Double) -> Modified { setValue(StackElementContract.spacing, value) }

    /// Whether children continue on another line when they run out of room along the stack's axis.
    /// The stack uses one line when no length is offered along that axis.
    public func wraps(_ value: Bool) -> Modified { setValue(StackElementContract.wraps, value) }

    /// The gap between wrapped lines: rows in a horizontal stack, columns in a vertical one.
    /// Zero lets the lines meet while retaining the gap between children in each line.
    public func lineSpacing(_ value: Double) -> Modified { setValue(StackElementContract.lineSpacing, value) }

    /// Where a wrapped line stands along the stack's axis when it has room left: at its start by default.
    public func lineAlignment(_ value: TextAlignment) -> Modified { setValue(StackElementContract.lineAlignment, value) }
}

extension StackElement {
    /// Drives the gap between children and, unless overridden, between their lines.
    public func spacing(_ state: Binding<Double>) -> Modified { twin(StackElementContract.spacing, by: state) }

    /// Drives whether the stack wraps onto further lines.
    public func wraps(_ state: Binding<Bool>) -> Modified { twin(StackElementContract.wraps, by: state) }

    /// Drives the independent gap between wrapped lines.
    public func lineSpacing(_ state: Binding<Double>) -> Modified { twin(StackElementContract.lineSpacing, by: state) }

    /// Drives the alignment of wrapped lines along the stack's axis.
    public func lineAlignment(_ state: Binding<TextAlignment>) -> Modified { twin(StackElementContract.lineAlignment, by: state) }
}
