// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A text field for what to search for, shown as the platform's search field.
///
///     SearchField($query)
///         .placeholder("Search the list")
///         .onSubmitted { runTheSearch() }
///
/// A TextField that says what it is for: the platform draws the magnifier and the
/// button that empties it, which `.showsClearButton(false)` takes away where the
/// platform's search field lets it go, and the keyboard's return key searches.
/// What is searched for is never hidden: a field hiding its words is a
/// `TextField`.
///
/// Use it in the page content for a regular input. On a bar - `.toolbar { }`,
/// `.toolbar(.bottom) { }`, a `Toolbar` - it is that bar's native search, a field
/// where there is room for one, else its magnifier (`.collapses(_:)`). Read and
/// write the query through its binding.
///
/// Given a binding the field shows the value and writes every edit back; given a
/// plain string it shows that, and `.onTextChanged` is how what is typed gets
/// anywhere.
public struct SearchField: TextInput, TextualElement, FontElement, TextAlignmentElement, BorderElement,
    TextFieldElement, SubmitElement {
    /// The node this control describes.
    public var node: Node

    /// Empty, for an initializer to fill.
    init() {
        node = Node(contract: SearchFieldContract.self)
    }

    /// A search box showing `text`. One-way: what is typed goes nowhere without
    /// `.onTextChanged`.
    public init(_ text: String) {
        node = Node(contract: SearchFieldContract.self)
        node.write(TextElementContract.text, text)
    }

    /// Two-way: shows what the binding holds, and writes back what is typed.
    public init(_ state: Binding<String>) {
        self = SearchField().text(state)
    }

    /// Its text from a state carried both ways.
    func text(_ state: Binding<String>) -> Modified {
        words(TextElementContract.text.token, by: state, direction: .inOut)
    }
}


