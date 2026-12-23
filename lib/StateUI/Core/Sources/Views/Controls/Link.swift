// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Words that open an address - a page in the browser, a mail, a call - in
/// the application the system gives it, as `application.launch` does.
///
///     Link("Terms of use", address: "https://stateui.dev/terms")
///     Link("Write to us", address: "mailto:hello@stateui.dev")
///
/// It stands as the platform's own link where it has one, and as a button drawn as one elsewhere; a screen reader
/// names it by its words, and calls it a link where the platform's accessibility has the role. A host knows the
/// address, so a page's link is one the browser opens in a new tab. An address naming no scheme, or one the platform
/// will not open, opens nothing. It stands at its words' size at the start of its slot unless an alignment says
/// otherwise; a link in a box is painted - its `background`, `shape` and `padding`. On a bar or in a menu it opens the same address.
///
/// A link with a picture says it by a `Label` in place of its words:
///
///     Link(address: "https://stateui.dev/docs") { Label("Documentation", icon: .link) }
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
    public init(_ text: Binding<String>, address: String) {
        self.init()
        node.write(ButtonContract.address, address)
        self = setValue(TextElementContract.text, on: text, as: .oneWay)
    }

    /// A link saying what one state holds and opening the address another holds, each written by the host as it
    /// changes, at no render.
    ///
    /// - Parameters:
    ///   - text: the state its words are read from.
    ///   - address: the state the address is read from.
    public init(_ text: Binding<String>, address: Binding<String>) {
        self.init()
        self = words(ButtonContract.address, by: address).setValue(TextElementContract.text, on: text, as: .oneWay)
    }

    /// A link opening `address` and saying what `label` does: its words, their picture and where it stands.
    ///
    ///     Link(address: "https://stateui.dev/docs") {
    ///         Label("Documentation", icon: .link).iconSide(.end)
    ///     }
    public init(address: String, label: () -> Label) {
        self = label().describing(Link(), called: "Link")
        node.write(ButtonContract.address, address)
    }

    /// The same, opening the address a state holds, written by the host as it changes, at no render.
    public init(address: Binding<String>, label: () -> Label) {
        self = label().describing(Link(), called: "Link").words(ButtonContract.address, by: address)
    }

    /// A link opening `address` and showing `content` in place of what `label` says, whose words name it still; a menu and a
    /// bar show the label and never make the content.
    public init<Content: Views>(
        address: String, label: () -> Label, @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(address: address, label: label)
        node.stand(content: content)
    }

    /// The same, opening the address a state holds.
    public init<Content: Views>(
        address: Binding<String>, label: () -> Label, @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(address: address, label: label)
        node.stand(content: content)
    }

    /// A link opening `address` and showing `content` in place of its words, which name it still.
    ///
    ///     Link("StateUI's documentation", address: "https://stateui.dev/docs") {
    ///         HStack {
    ///             Image(.link)
    ///             Text("Documentation")
    ///         }
    ///     }
    ///
    /// The content is passive views - words, pictures, shapes and the layouts holding them; a click on them is the
    /// link's.
    public init<Content: Views>(_ text: String, address: String, @ViewBuilder content: @escaping () -> Content) {
        self.init(text, address: address)
        node.stand(content: content)
    }

    /// The same, opening the address a state holds.
    public init<Content: Views>(
        _ text: String, address: Binding<String>, @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(text, address: address)
        node.stand(content: content)
    }

    /// The same, its words carried from a state.
    public init<Content: Views>(
        _ text: Binding<String>, address: String, @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(text, address: address)
        node.stand(content: content)
    }

    /// The same, its words and its address each carried from a state.
    public init<Content: Views>(
        _ text: Binding<String>, address: Binding<String>, @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(text, address: address)
        node.stand(content: content)
    }
}
