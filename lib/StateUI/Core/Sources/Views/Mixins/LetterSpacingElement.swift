// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The space between the letters of words drawn as written - worn by `Text`,
/// `Button` and `TextSpan`; a field's words are the user's, a picker's a
/// formatted value.
public protocol LetterSpacingElement: PropertyContainer {}

extension LetterSpacingElement {
    /// The space added between letters, in device units.
    public func letterSpacing(_ value: Double) -> Modified {
        setValue(LetterSpacingElementContract.letterSpacing, value)
    }
}

extension LetterSpacingElement where Self: VisualElement {
    /// `letterSpacing` from a state, `$x`: the host animates the property to
    /// each new value, and no view is rebuilt for it.
    public func letterSpacing(_ state: Binding<Double>) -> Modified {
        twin(LetterSpacingElementContract.letterSpacing, by: state)
    }
}
