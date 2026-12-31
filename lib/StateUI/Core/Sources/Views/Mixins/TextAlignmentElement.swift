// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Where a control's text sits inside the control - not where the control
/// sits in its parent, which is `alignment(horizontal:vertical:)`.
public protocol TextAlignmentElement: VisualElementProperties {}

extension TextAlignmentElement {
    /// Where the text sits across the control's own width: at its start, center or end, which follow the writing
    /// direction.
    ///
    ///     @State private var amount = ""
    ///
    ///     TextField($amount).textAlignment(horizontal: .end)
    public func textAlignment(horizontal: TextAlignment) -> Modified {
        setValue(TextAlignmentElementContract.horizontalTextAlignment, horizontal)
    }
}

extension TextAlignmentElement where Self: VisualElement {
    /// `textAlignment(horizontal:)` from a state, `$x`: the host sets each new value as it stands, and no view is
    /// rebuilt for it.
    public func textAlignment(horizontal: Binding<TextAlignment>) -> Modified {
        twin(TextAlignmentElementContract.horizontalTextAlignment, by: horizontal)
    }
}
