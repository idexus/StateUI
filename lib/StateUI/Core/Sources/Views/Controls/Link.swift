// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Words that open an address - a page in the browser, a mail, a call - in
/// the application the system gives it, as `application.launch` does.
///
///     Link("Terms of use", address: "https://stateui.dev/terms")
///     Link("Write to us", address: "mailto:hello@stateui.dev")
///     Link("Open on GitHub", address: repository).kind(.button)
///
/// It stands as the platform's own link where it has one, and as a button drawn as one elsewhere; a screen reader
/// names it by its words, and calls it a link where the platform's accessibility has the role. Given `.kind(.button)`
/// it stands as the platform's button and opens its address still - a button to a screen reader, and in a browser
/// the page's link drawn as a button, a link to one. A host knows the address, so a page's link is one the browser
/// opens in a new tab. An address the platform will not open opens nothing. In a link's form it
/// stands at its words' size at the start of its slot unless an alignment says otherwise. In a menu, on a bar or
/// among a panel's tools it is the command opening its address.
///
/// It is the button's node holding an address, so it takes what a button's words and box take - a font, a picture
/// beside its words, room inside, an outline, a shortcut - and nothing of a button's menu or its role in a window.
public struct Link: ElementView, TextualElement, LetterSpacingElement, FontElement, PaddingElement, BorderElement,
    ControlContentElement, ContentModeElement, ButtonProperties, IconPlacementElement, TextAndIconElement, FocusElement,
    PressElement, ShortcutElement, LineBreakElement, ClickElement {
    /// The node this control describes: a button's, in a link's form, holding the address.
    public var node: Node

    /// A link is the button holding its address: that button owns its content.
    public static var contentOwner: NodeType { ButtonContract.nodeType }

    /// A link with no words and no address, for an initializer to fill.
    init() {
        node = Node(contract: ButtonContract.self)
        node.write(ButtonContract.kind, .link)
    }

    /// A link saying `text` and opening `address`.
    public init(_ text: String, address: String) {
        self.init()
        node.write(TextElementContract.text, text)
        node.write(ButtonContract.address, address)
    }

    /// A link saying `text` and opening the address a state holds, written by
    /// the host as it changes, at no render.
    ///
    /// - Parameters:
    ///   - text: its words.
    ///   - address: the state the address is read from.
    public init(_ text: String, address: Binding<String>) {
        self.init()
        node.write(TextElementContract.text, text)
        self = words(ButtonContract.address, by: address)
    }

    /// A link saying what a state holds, `$x`, and opening `address`: the host writes each new text, and no view is
    /// built again.
    public init(_ state: Binding<String>, address: String) {
        self.init()
        node.write(ButtonContract.address, address)
        self = setValue(TextElementContract.text, on: state, as: .oneWay)
    }

    /// A link saying what one state holds and opening the address another holds, each written by the host as it
    /// changes, at no render.
    ///
    /// - Parameters:
    ///   - state: the state its words are read from.
    ///   - address: the state the address is read from.
    public init(_ state: Binding<String>, address: Binding<String>) {
        self.init()
        self = words(ButtonContract.address, by: address).setValue(TextElementContract.text, on: state, as: .oneWay)
    }

    /// A link opening `address` and showing `content` in place of its words, which name it still.
    ///
    ///     Link("Documentation", address: "https://stateui.dev/docs") { face in
    ///         HStack {
    ///             Image(.link)
    ///             face.text
    ///         }
    ///     }
    ///
    /// The content is passive views - words, pictures, shapes and the layouts holding them; a click on them is the
    /// link's. It is handed the link's face - `face.text`, its words as a text - or takes it unnamed, `{ _ in … }`.
    public init<Content: Views>(
        _ text: String, address: String, @ViewBuilder content: @escaping (ControlFace<Link>) -> Content
    ) {
        self.init(text, address: address)
        node.stand(content: content, words: .written(text))
    }

    /// The same, opening the address a state holds.
    public init<Content: Views>(
        _ text: String, address: Binding<String>, @ViewBuilder content: @escaping (ControlFace<Link>) -> Content
    ) {
        self.init(text, address: address)
        node.stand(content: content, words: .written(text))
    }

    /// The same, its words carried from a state.
    public init<Content: Views>(
        _ state: Binding<String>, address: String, @ViewBuilder content: @escaping (ControlFace<Link>) -> Content
    ) {
        self.init(state, address: address)
        node.stand(content: content, words: .carried(state))
    }

    /// The same, its words and its address each carried from a state.
    public init<Content: Views>(
        _ state: Binding<String>, address: Binding<String>,
        @ViewBuilder content: @escaping (ControlFace<Link>) -> Content
    ) {
        self.init(state, address: address)
        node.stand(content: content, words: .carried(state))
    }

    /// The form it takes: `.link`, the platform's link, as a link of no kind is; `.button`, the platform's button,
    /// opening its address as it is chosen. Another kind is another native control, made anew.
    ///
    ///     Link("Open on GitHub", address: repository).kind(.button)
    public func kind(_ kind: ButtonKind) -> Modified {
        setValue(ButtonContract.kind, kind)
    }
}
