// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A line under the text, through it, or both - worn by `Text` and
/// `TextSpan`.
public protocol TextDecorationsElement: PropertyContainer {}

extension TextDecorationsElement {
    /// A line under the text, through it, or both.
    ///
    ///     Text("Sold out").textDecorations(.strikethrough)
    public func textDecorations(_ value: TextDecorations) -> Modified {
        setValue(TextDecorationsElementContract.textDecorations, value)
    }
}

extension TextDecorationsElement where Self: VisualElement {
    /// `textDecorations` from a state, `$x`: the host sets each new value as it
    /// stands, and no view is rebuilt for it.
    public func textDecorations(_ state: Binding<TextDecorations>) -> Modified {
        twin(TextDecorationsElementContract.textDecorations, by: state)
    }
}
