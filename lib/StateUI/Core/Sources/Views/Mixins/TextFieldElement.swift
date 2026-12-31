// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a field of one line holds beside its words, a text field's and a search field's alike.
public protocol TextFieldElement: PropertyContainer {}

extension TextFieldElement {
    /// Whether the field shows the native button that empties it - while there is text and the field has the focus,
    /// on platforms whose field provides one. A field saying nothing shows what its platform's field shows by itself:
    /// a search field's button, most often, and a plain field's on some platforms.
    public func showsClearButton(_ value: Bool) -> Modified {
        setValue(TextFieldElementContract.showsClearButton, value)
    }
}

extension TextFieldElement where Self: VisualElement {
    /// `showsClearButton` from a state, `$x`: the host sets each new value as
    /// it stands, and no view is rebuilt for it.
    public func showsClearButton(_ state: Binding<Bool>) -> Modified {
        twin(TextFieldElementContract.showsClearButton, by: state)
    }
}
