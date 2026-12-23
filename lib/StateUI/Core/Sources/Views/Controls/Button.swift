// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a `Button` and a `Link` share: a style may give either its picture, which its own `Label` stands over.
public protocol ButtonProperties: PropertyContainer {}

/// A button: its words, and its action - what choosing it does, the one thing a button is for.
///
///     @State private var counter = 0
///     …
///     Button("Increment") { counter += 1 }
///         .background(.cornflowerBlue)
///         .shape(.roundedRectangle(8))
///
/// An action runs on the main actor. One that awaits passes through a gate, which says what a click does while it
/// runs - `Button("Load", policy: .ignoreWhileRunning) { items = try await load() }` - and the interface goes on
/// updating while it is suspended. A button with a picture says it by a `Label` in place of its words:
///
///     Button(action: save) { Label("Save", icon: .save) }
///
/// `.shows(.iconOnly)` shows the picture alone, the words still naming it to assistive technology. A button that only
/// opens a menu is a `Menu`.
public struct Button: ElementView, TextualElement, LetterSpacingElement, FontElement, PaddingElement, BorderElement,
    ControlContentElement,
    ContentModeElement, ButtonProperties, IconPlacementElement, ButtonMenuElement, TextAndIconElement, FocusElement, PressElement,
    ShortcutElement, LineBreakElement {
    /// The node this control describes.
    public var node: Node

    /// A button owns its content itself.
    public static var contentOwner: NodeType { ButtonContract.nodeType }

    /// A button with the words `text` running `action` when it is chosen - clicked, tapped, or chosen by the
    /// keyboard.
    ///
    ///     Button("Save") { save() }
    public init(_ text: String, action: @escaping @MainActor () throws -> Void) {
        self.init(text)
        node.addHandler(ClickElementContract.clicked.token, action)
    }

    /// The same, with an action that awaits: `policy` says what a click does while a run is under way.
    ///
    ///     Button("Load", policy: .ignoreWhileRunning) { items = try await load() }
    public init(_ text: String, policy: GatePolicy, action: @escaping EventHandler) {
        self.init(text)
        node.addHandler(ClickElementContract.clicked.token, policy: policy, action)
    }

    /// A button whose words are carried from a state - written by the host as they change, at no render - running
    /// `action` when it is chosen.
    ///
    ///     Button($title) { save() }
    public init(_ text: Binding<String>, action: @escaping @MainActor () throws -> Void) {
        self.init(text)
        node.addHandler(ClickElementContract.clicked.token, action)
    }

    /// The same, with an action that awaits: `policy` says what a click does while a run is under way.
    public init(_ text: Binding<String>, policy: GatePolicy, action: @escaping EventHandler) {
        self.init(text)
        node.addHandler(ClickElementContract.clicked.token, policy: policy, action)
    }

    /// A button running `action` when it is chosen and saying what `label` does: its words, their picture and where it
    /// stands.
    ///
    ///     Button(action: save) {
    ///         Label("Save", icon: .save).iconSide(.top)
    ///     }
    ///
    /// A menu and a bar show the words and the picture, and stand them their own way.
    public init(action: @escaping @MainActor () throws -> Void, label: () -> Label) {
        self = label().describing(Button(), called: "Button")
        node.addHandler(ClickElementContract.clicked.token, action)
    }

    /// The same, with an action that awaits: `policy` says what a click does while a run is under way.
    ///
    ///     Button(policy: .ignoreWhileRunning) {
    ///         items = try await load()
    ///     } label: {
    ///         Label("Load", icon: .download)
    ///     }
    public init(policy: GatePolicy, action: @escaping EventHandler, label: () -> Label) {
        self = label().describing(Button(), called: "Button")
        node.addHandler(ClickElementContract.clicked.token, policy: policy, action)
    }

    /// A button running `action` when it is chosen and showing `content` in place of what `label` says, whose words name it
    /// still; a menu and a bar show the label and never make the content.
    ///
    ///     Button(action: openAccount) {
    ///         Label("My account", icon: .person)
    ///     } content: {
    ///         AccountCard()
    ///     }
    public init<Content: Views>(
        action: @escaping @MainActor () throws -> Void, label: () -> Label, @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(action: action, label: label)
        node.stand(content: content)
    }

    /// The same, with an action that awaits: `policy` says what a click does while a run is under way.
    public init<Content: Views>(
        policy: GatePolicy, action: @escaping EventHandler, label: () -> Label,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(policy: policy, action: action, label: label)
        node.stand(content: content)
    }

    /// A button running `action` when it is chosen and showing `content` in place of its words, which name it still.
    ///
    ///     Button("My account") {
    ///         openAccount()
    ///     } content: {
    ///         HStack {
    ///             Text("My account")
    ///             Spacer()
    ///             Image(.forward)
    ///         }
    ///     }
    ///
    /// The content is passive views - words, pictures, shapes and the layouts holding them. The button keeps what it
    /// is for, its name to assistive technology, its frame and its focus; a menu and a bar show its words and its
    /// picture, and never make the content.
    public init<Content: Views>(
        _ text: String, action: @escaping @MainActor () throws -> Void, @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(text, action: action)
        node.stand(content: content)
    }

    /// The same, with an action that awaits: `policy` says what a click does while a run is under way.
    public init<Content: Views>(
        _ text: String, policy: GatePolicy, action: @escaping EventHandler, @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(text, policy: policy, action: action)
        node.stand(content: content)
    }

    /// A button whose words are carried from a state, running `action` when it is chosen and showing `content` in
    /// place of its words, which name it still.
    public init<Content: Views>(
        _ text: Binding<String>, action: @escaping @MainActor () throws -> Void,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(text, action: action)
        node.stand(content: content)
    }

    /// The same, with an action that awaits: `policy` says what a click does while a run is under way.
    public init<Content: Views>(
        _ text: Binding<String>, policy: GatePolicy, action: @escaping EventHandler,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(text, policy: policy, action: action)
        node.stand(content: content)
    }

    /// A button of the words `text` and no action: a specimen a host's tests are handed, and the button a `Menu`
    /// is made of.
    @_spi(Host) public init(_ text: String) {
        node = Node(contract: ButtonContract.self)
        node.write(TextElementContract.text, text)
    }

    /// A button whose words are carried from a state, and no action: a specimen, and a `Menu`'s button.
    @_spi(Host) public init(_ state: Binding<String>) {
        self = Button().text(state)
    }

    /// A button saying what `label` does, and no action: a specimen a host's tests are handed.
    @_spi(Host) public init(label: () -> Label) {
        self = label().describing(Button(), called: "Button")
    }

    /// A button with no words and no action: a specimen of what no author writes.
    @_spi(Host) public init() {
        node = Node(contract: ButtonContract.self)
    }

    /// What the button stands for in its window: `.normal`, an ordinary action, as a button of no role is; `.primary`,
    /// its main action, drawn with the platform's emphasis and pressed by Return; `.cancel`, the way out, pressed by
    /// Escape; `.destructive`, an action that destroys something. A shortcut the button states takes the place of its role's key, and a field being typed into
    /// keeps Return. Said where the button is written, it takes no state: the window hands its keys to the buttons
    /// it shows.
    ///
    ///     Button("Cancel") { dismiss() }.role(.cancel)
    ///     Button("Save") { save() }.role(isDefault ? .primary : .normal)
    public func role(_ role: ButtonRole) -> Modified {
        setValue(ButtonContract.role, role)
    }
}

/// Which side of the words a picture stands on.
public enum IconSide: Int32, Sendable, CaseIterable, HostRepresentable {
    /// Where the place showing it puts one, the default: before the words on a button and on a label among views, and as
    /// the platform does in a picker's form - over them on a phone's bar of tabs.
    case automatic = 4

    /// Before the words, on the side a line starts from.
    case start = 0

    /// Above them.
    case top = 1

    /// After them, on the side a line ends.
    case end = 2

    /// Below them.
    case bottom = 3
}

extension IconSide: StateChoice {}

