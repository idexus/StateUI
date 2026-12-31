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
    public init(_ text: String, isOn: Binding<Bool>) {
        self = Toggle(isOn).text(text)
    }

    /// A toggle whose words are carried from a state, written by the host as they change, at no render; on or off.
    /// One-way: the flip goes nowhere without `.onToggled`.
    public init(_ text: Binding<String>, isOn: Bool) {
        self = Toggle(isOn).text(text)
    }

    /// A toggle whose words are carried from a state, two-way: shows what the binding holds, and writes back what is
    /// flipped.
    ///
    ///     Toggle($label, isOn: $wifi)
    public init(_ text: Binding<String>, isOn: Binding<Bool>) {
        self = Toggle(isOn).text(text)
    }

    /// A toggle saying what `label` does - its words, their picture and where it stands - on or off. One-way: the flip goes
    /// nowhere without `.onToggled`.
    public init(isOn: Bool, label: () -> Label) {
        self = label().describing(Toggle(isOn), called: "Toggle")
    }

    /// A toggle saying what `label` does, two-way: shows what the binding holds, and writes back what is flipped.
    ///
    ///     Toggle(isOn: $favorite) { Label("Favorite", icon: .star) }
    ///         .kind(.button)
    ///
    /// Its picture shows on a toggle's button, in a menu and on a bar - another one for off where the label reads the state,
    /// `Label("Lock", icon: locked ? .lock : .unlock)`; a switch or a box among views shows its words alone, the picture left
    /// out, said.
    public init(isOn: Binding<Bool>, label: () -> Label) {
        self = label().describing(Toggle(isOn), called: "Toggle")
    }

    /// A toggle showing `content` in place of what `label` says, whose words name it still, its switch or its box beside it;
    /// on or off. A menu and a bar show the label and never make the content.
    public init<Content: Views>(isOn: Bool, label: () -> Label, @ViewBuilder content: @escaping () -> Content) {
        self.init(isOn: isOn, label: label)
        node.stand(content: content)
    }

    /// The same, two-way: shows what the binding holds, and writes back what is flipped.
    public init<Content: Views>(
        isOn: Binding<Bool>, label: () -> Label, @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(isOn: isOn, label: label)
        node.stand(content: content)
    }

    /// A toggle showing `content` where its words stand - which name it still - its switch or its box beside them;
    /// on or off. One-way: the flip goes nowhere without `.onToggled`.
    public init<Content: Views>(_ text: String, isOn: Bool, @ViewBuilder content: @escaping () -> Content) {
        self.init(text, isOn: isOn)
        node.stand(content: content)
    }

    /// A toggle showing `content` where its words stand - which name it still - its switch or its box beside them,
    /// two-way: shows what the binding holds, and writes back what is flipped.
    ///
    ///     Toggle("Notifications", isOn: $notifications) {
    ///         VStack {
    ///             Text("Notifications")
    ///             Text("Sound and badge")
    ///         }
    ///     }
    ///
    /// The content is passive views - words, pictures, shapes and the layouts holding them.
    public init<Content: Views>(
        _ text: String, isOn: Binding<Bool>, @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(text, isOn: isOn)
        node.stand(content: content)
    }

    /// The same, its words carried from a state; on or off.
    public init<Content: Views>(
        _ text: Binding<String>, isOn: Bool, @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(text, isOn: isOn)
        node.stand(content: content)
    }

    /// The same, its words carried from a state, two-way.
    public init<Content: Views>(
        _ text: Binding<String>, isOn: Binding<Bool>, @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(text, isOn: isOn)
        node.stand(content: content)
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

    /// Whether it is on.
    func isOn(_ value: Bool) -> Modified {
        setValue(ToggleElementContract.isOn, value)
    }

    /// Whether it is on, from a state carried both ways.
    func isOn(_ state: Binding<Bool>) -> Modified {
        plain(ToggleElementContract.isOn.token, by: state, direction: .inOut)
    }
}
