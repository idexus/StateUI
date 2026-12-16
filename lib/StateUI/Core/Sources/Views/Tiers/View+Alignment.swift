// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension ViewProperties {
    /// Where the view sits across the width its parent gives it: filling it, or at its start, center or end,
    /// taking only the room it needs. The height keeps where it sits.
    ///
    ///     Button("Save") { save() }.alignment(horizontal: .center)
    public func alignment(horizontal: HorizontalAlignment) -> Modified {
        setValue(ViewContract.horizontalAlignment, horizontal)
    }

    /// Where the view sits across the height its parent gives it: filling it, or at its top, center, bottom or
    /// first baseline. The width keeps where it sits.
    public func alignment(vertical: VerticalAlignment) -> Modified {
        setValue(ViewContract.verticalAlignment, vertical)
    }

    /// Where the view sits across both: each axis as its own form sets it.
    ///
    ///     Text("Draft").alignment(horizontal: .end, vertical: .top)
    public func alignment(horizontal: HorizontalAlignment, vertical: VerticalAlignment) -> Modified {
        writing { $0.setValue(ViewContract.horizontalAlignment, horizontal).setValue(ViewContract.verticalAlignment, vertical) }
    }
}

extension View {
    /// `alignment(horizontal:)` from a state, `$x`: the host sets each new value as it stands, and no view is
    /// rebuilt for it.
    public func alignment(horizontal: Binding<HorizontalAlignment>) -> Modified {
        twin(ViewContract.horizontalAlignment, by: horizontal)
    }

    /// `alignment(vertical:)` from a state, `$x`: the host sets each new value as it stands, and no view is
    /// rebuilt for it.
    public func alignment(vertical: Binding<VerticalAlignment>) -> Modified {
        twin(ViewContract.verticalAlignment, by: vertical)
    }

    /// Both axes, the width from a state.
    public func alignment(horizontal: Binding<HorizontalAlignment>, vertical: VerticalAlignment) -> Modified {
        writing { $0.twin(ViewContract.horizontalAlignment, by: horizontal).setValue(ViewContract.verticalAlignment, vertical) }
    }

    /// Both axes, the height from a state.
    public func alignment(horizontal: HorizontalAlignment, vertical: Binding<VerticalAlignment>) -> Modified {
        writing { $0.setValue(ViewContract.horizontalAlignment, horizontal).twin(ViewContract.verticalAlignment, by: vertical) }
    }

    /// Both axes, each from a state.
    public func alignment(horizontal: Binding<HorizontalAlignment>, vertical: Binding<VerticalAlignment>) -> Modified {
        writing { $0.twin(ViewContract.horizontalAlignment, by: horizontal).twin(ViewContract.verticalAlignment, by: vertical) }
    }
}
