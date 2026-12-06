// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// `Button`'s own properties, shared by the control and its `Style<Button>`.
public protocol ButtonProperties: PropertyContainer {}

extension ButtonProperties {
    /// The picture beside the caption - a file among the application's image
    /// resources, by name; see `Image`. A button standing for its picture
    /// alone keeps its words, which name it to assistive technology:
    ///
    ///     Button("Surprise me") { surprise() }.icon("nav_surprise.png")
    ///     Button("Delete") { delete() }.icon("trash.png").shows(.iconOnly)
    public func icon(_ value: ImageSource) -> Modified {
        setValue(IconElementContract.icon, value)
    }

    /// Which side of the caption the icon stands on. `.start`, the default,
    /// is the side a line of text starts from, so it follows the layout
    /// direction.
    ///
    ///     Button("Surprise me") { surprise() }
    ///         .icon("nav_surprise.png")
    ///         .iconSide(.start)
    ///         .iconSpacing(8)
    public func iconSide(_ value: IconSide) -> Modified {
        setValue(ButtonContract.iconSide, value)
    }

    /// The gap between the icon and the caption, in device units.
    public func iconSpacing(_ value: Double) -> Modified {
        setValue(ButtonContract.iconSpacing, value)
    }

    /// The side of the square the icon stands in, in points: a platform's glyph is drawn to fit it and a picture is
    /// fitted in it as its content mode says; the platform's own size unless set.
    ///
    ///     Button("Save") { save() }.icon(.platform(.download)).shows(.iconOnly).iconSize(14)
    public func iconSize(_ value: Double) -> Modified {
        precondition(value > 0 && value.isFinite, "an icon's size is a finite number of points above nought")
        return setValue(ButtonContract.iconSize, value)
    }
}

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
/// updating while it is suspended. A button that only opens a menu is a `Menu`; a picture standing for the words is
/// `.icon(…)` with `.shows(.iconOnly)`, the words still naming it to assistive technology.
public struct Button: ElementView, TextualElement, LetterSpacingElement, FontElement, PaddingElement, BorderElement,
    ContentModeElement, ButtonProperties, ButtonMenuElement, TextAndIconElement, FocusElement, PressElement,
    ShortcutElement, LineBreakElement {
    /// The node this control describes.
    public var node: Node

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
        node.addHandler(ClickElementContract.clicked.token, gate: .own(policy), action)
    }

    /// The same, through `gate`, which every action and task written with it shares.
    public init(_ text: String, gate: Gate, action: @escaping EventHandler) {
        self.init(text)
        node.addHandler(ClickElementContract.clicked.token, gate: .shared(gate), action)
    }

    /// A button whose words are carried from a state - written by the host as they change, at no render - running
    /// `action` when it is chosen.
    ///
    ///     Button($title) { save() }
    public init(_ state: Binding<String>, action: @escaping @MainActor () throws -> Void) {
        self.init(state)
        node.addHandler(ClickElementContract.clicked.token, action)
    }

    /// The same, with an action that awaits: `policy` says what a click does while a run is under way.
    public init(_ state: Binding<String>, policy: GatePolicy, action: @escaping EventHandler) {
        self.init(state)
        node.addHandler(ClickElementContract.clicked.token, gate: .own(policy), action)
    }

    /// The same, through `gate`, which every action and task written with it shares.
    public init(_ state: Binding<String>, gate: Gate, action: @escaping EventHandler) {
        self.init(state)
        node.addHandler(ClickElementContract.clicked.token, gate: .shared(gate), action)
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

/// Which side of a button's caption its picture is on.
public enum IconSide: Int32, Sendable, HostRepresentable {
    /// Before the words, on the side a line starts from - the default.
    case start = 0

    /// Above them.
    case top = 1

    /// After them, on the side a line ends.
    case end = 2

    /// Below them.
    case bottom = 3
}

extension IconSide: StateChoice {}

extension Button {
    /// `iconSide` from a state, `$x`: the host sets each new value as it
    /// stands, and no view is rebuilt for it.
    public func iconSide(_ state: Binding<IconSide>) -> Modified {
        twin(ButtonContract.iconSide, by: state)
    }

    /// `iconSpacing` from a state, `$x`: the host animates the property to each
    /// new value, and no view is rebuilt for it.
    public func iconSpacing(_ state: Binding<Double>) -> Modified {
        twin(ButtonContract.iconSpacing, by: state)
    }

    /// `iconSize` from a state, `$x`: the host sets each new value as it stands, and no view is rebuilt for it.
    public func iconSize(_ state: Binding<Double>) -> Modified {
        twin(ButtonContract.iconSize, by: state)
    }
}
