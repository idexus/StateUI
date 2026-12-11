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
/// Its words are its own: a screen reader names the toggle by them, and a tap on them flips it where the platform's
/// own words do - a check box's everywhere, a switch's but on Windows, whose switch says its words over its track.
/// Content written after `isOn:` stands views of the author's in their place, the switch or the box kept beside
/// them. A `Picker` presented as radio buttons (`.kind(.radio)`) is what to reach for once there are more than two
/// answers.
public struct Toggle: ElementView, TextualElement, FontElement, TintElement, FocusElement, TextAndIconElement,
    ShortcutElement, ToggleElement, BorderElement, IconPlacementElement, PaddingElement, ControlContentElement {
    /// The node this control describes.
    public var node: Node

    /// A part's `of: Toggle.self` names the toggle holding it.
    public static var contentOwner: NodeType { ToggleContract.nodeType }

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

    /// A toggle showing `content` where its words stand - which name it still - its switch or its box beside them;
    /// on or off. One-way: the flip goes nowhere without `.onToggled`.
    public init<Content: Views>(
        _ text: String, isOn: Bool, @ViewBuilder content: @escaping (ControlFace<Toggle>) -> Content
    ) {
        self.init(text, isOn: isOn)
        node.stand(content: content, words: .written(text))
    }

    /// A toggle showing `content` where its words stand - which name it still - its switch or its box beside them,
    /// two-way: shows what the binding holds, and writes back what is flipped.
    ///
    ///     Toggle("Notifications", isOn: $notifications) { face in
    ///         VStack {
    ///             face.text
    ///             Text("Sound and badge")
    ///         }
    ///     }
    ///
    /// The content is passive views - words, pictures, shapes and the layouts holding them. It is handed the
    /// toggle's face - `face.text`, its words as a text - or takes it unnamed, `{ _ in … }`.
    public init<Content: Views>(
        _ text: String, isOn state: Binding<Bool>, @ViewBuilder content: @escaping (ControlFace<Toggle>) -> Content
    ) {
        self.init(text, isOn: state)
        node.stand(content: content, words: .written(text))
    }

    /// The same, its words carried from a state; on or off.
    public init<Content: Views>(
        _ state: Binding<String>, isOn: Bool, @ViewBuilder content: @escaping (ControlFace<Toggle>) -> Content
    ) {
        self.init(state, isOn: isOn)
        node.stand(content: content, words: .carried(state))
    }

    /// The same, its words carried from a state, two-way.
    public init<Content: Views>(
        _ state: Binding<String>, isOn: Binding<Bool>, @ViewBuilder content: @escaping (ControlFace<Toggle>) -> Content
    ) {
        self.init(state, isOn: isOn)
        node.stand(content: content, words: .carried(state))
    }

    /// Its form: the platform's own for an on/off setting where unsaid - among a toolbar's tools a button - a switch, a
    /// box that is ticked, or a button that stays pressed while it is on. Another form makes the toggle anew, keeping
    /// what it holds.
    ///
    ///     Toggle("Wi-Fi", isOn: $wifi)
    ///         .kind(.switch)
    public func kind(_ value: ToggleKind) -> Modified {
        setValue(ToggleContract.kind, value)
    }

    /// Its picture, both ways - resolved from the application's image resources - shown on a toggle's button, in a
    /// menu and on a bar; a switch or a box among views shows its words alone, the picture left out, said.
    /// `.icon(on:off:)` gives it one for each state.
    ///
    ///     Toggle("Lock", isOn: $locked)
    ///         .kind(.button)
    ///         .icon(.lock)
    ///         .shows(.iconOnly)
    public func icon(_ value: ImageSource) -> Modified {
        setValue(IconElementContract.icon, value)
    }

    /// Whether it is on.
    func isOn(_ value: Bool) -> Modified {
        setValue(ToggleElementContract.isOn, value)
    }

    /// Whether it is on, from a state carried both ways.
    func isOn(_ state: Binding<Bool>) -> Modified {
        plain(ToggleElementContract.isOn.token, by: state, direction: .inOut)
    }
}
