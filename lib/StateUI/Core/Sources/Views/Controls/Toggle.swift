// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// An on/off setting, and the words it says beside it, in the form the platform gives one - or the one `kind` says.
///
///     Toggle("Wi-Fi", isOn: $wifi)
///     Toggle("I agree to the terms", isOn: $agreed)
///         .kind(.checkbox)
///
/// Given a binding it shows the value and writes every flip back. Given a plain `Bool` it shows that and reports
/// nothing, so `.onToggled` is how the flip gets anywhere.
///
/// Its words are its own: a tap on them flips it, and a screen reader names the toggle by them. A `Picker` presented
/// as radio buttons (`.kind(.radio)`) is what to reach for once there are more than two answers.
public struct Toggle: ElementView, TextualElement, TintElement, FocusElement, TextAndIconElement, ShortcutElement,
    ToggleElement {
    /// The node this control describes.
    public var node: Node

    /// The state its value is carried from, kept until the context it stands in is known: a menu or a bar reads it
    /// as the entry is described, where content carries it to the host.
    /// Design: docs/design/views/builders.md#a-toggle-in-a-menu-or-on-a-bar
    var isOnSource: Binding<Bool>?

    /// Empty, for an initializer to fill.
    init() {
        node = Node(contract: ToggleContract.self)
    }

    /// A toggle showing `isOn`. One-way: the flip goes nowhere without `.onToggled`.
    public init(_ isOn: Bool) {
        node = Node(contract: ToggleContract.self)
        node.write(ToggleElementContract.isOn, isOn)
    }

    /// Two-way: shows what the binding holds, and writes back what is flipped.
    public init(_ state: Binding<Bool>) {
        self = Toggle().isOn(state)
    }

    /// A toggle with its words beside it, on or off. One-way: the flip goes nowhere without `.onToggled`.
    public init(_ text: String, isOn: Bool) {
        self = Toggle(isOn).text(text)
    }

    /// A toggle with its words beside it, two-way: shows what the binding holds, and writes back what is flipped.
    ///
    ///     Toggle("Wi-Fi", isOn: $wifi)
    public init(_ text: String, isOn state: Binding<Bool>) {
        self = Toggle(state).text(text)
    }

    /// A toggle whose words are carried from a state, written by the host as they change, at no render; on or off.
    /// One-way: the flip goes nowhere without `.onToggled`.
    public init(_ state: Binding<String>, isOn: Bool) {
        self = Toggle(isOn).text(state)
    }

    /// A toggle whose words are carried from a state, two-way: shows what the binding holds, and writes back what is
    /// flipped.
    ///
    ///     Toggle($label, isOn: $wifi)
    public init(_ state: Binding<String>, isOn: Binding<Bool>) {
        self = Toggle(isOn).text(state)
    }

    /// Its form: the platform's own for an on/off setting where unsaid, a switch, or a box that is ticked. Another form
    /// makes the toggle anew, keeping what it holds.
    ///
    ///     Toggle("Wi-Fi", isOn: $wifi)
    ///         .kind(.switch)
    public func kind(_ value: ToggleKind) -> Modified {
        setValue(ToggleContract.kind, value)
    }

    /// Its picture, both ways - resolved from the application's image resources - shown where it stands in a menu or
    /// on a bar; among views a toggle shows its words alone, the picture left out, said. `.icon(on:off:)` gives it one
    /// for each state.
    public func icon(_ value: ImageSource) -> Modified {
        setValue(IconElementContract.icon, value)
    }

    /// Whether it is on.
    func isOn(_ value: Bool) -> Modified {
        setValue(ToggleElementContract.isOn, value)
    }

    /// Whether it is on, from a state carried both ways.
    func isOn(_ state: Binding<Bool>) -> Modified {
        var copy = plain(ToggleElementContract.isOn.token, by: state, direction: .inOut)
        copy.isOnSource = state
        return copy
    }
}
