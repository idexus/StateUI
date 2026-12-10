// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Words with a picture before them that nobody chooses - what a row holds, a section, a status: the face a button
/// shows, standing on its own.
///
///     Label("Home", icon: .home)
///
/// Among views StateUI composes it, its picture before its words in a row; a screen reader meets its words alone. On
/// a page's bar it is the bar's own words with their picture, standing where `.placement` puts them, as an action
/// does:
///
///     VStack { Text("Inbox") }
///         .toolbar(.bottom) {
///             Label("Synced", icon: .refresh).placement(at: .start)
///         }
public struct Label: View {
    /// Its words, with their look.
    private var words: Text

    /// Its picture.
    private let icon: ImageSource

    /// The side of the square its picture stands in; nil for the platform's own size.
    private var iconSize: Given<Double>?

    /// The gap between its picture and its words; nil for `spacing`.
    private var iconSpacing: Given<Double>?

    /// The color its words are written in, which an icon of the platform's before them is drawn in too; nil for
    /// the words' own.
    private var color: Given<Color>?

    /// The gap unless one is written.
    /// Design: docs/design/views/builders.md#a-label-among-views
    static let spacing = 6.0

    /// What every view's modifiers wrote on it.
    private var written = WrittenOnView()

    /// Words with a picture before them.
    public init(_ text: String, icon: ImageSource) {
        words = Text(text)
        self.icon = icon
    }

    /// Words carried from a state, `$x`, with a picture before them: the host writes each new text, and no view is
    /// built again.
    public init(_ state: Binding<String>, icon: ImageSource) {
        words = Text(state)
        self.icon = icon
    }

    /// Its picture before its words, in a row, both in its middle.
    public var body: some View {
        let row = HStack {
            picture
            words.verticalAlignment(.center)
        }
        switch iconSpacing {
        case nil: return row.spacing(Self.spacing)
        case .value(let gap)?: return row.spacing(gap)
        case .state(let gap)?: return row.spacing(gap)
        }
    }

    /// Its picture, which a screen reader leaves to its words, in its square where one is written.
    private var picture: Image {
        let picture = tinted(Image(icon).accessibilityPresence(.hidden).verticalAlignment(.center))
        switch iconSize {
        case nil: return picture
        case .value(let side)?: return picture.contentMode(.fit).width(side).height(side)
        case .state(let side)?: return picture.contentMode(.fit).width(side).height(side)
        }
    }
}

extension Label {
    /// What every view's modifiers give back: the label itself, so its own modifiers come after any of theirs.
    public typealias Modified = Self

    /// The placeholder its body is built under, with what every view's modifiers wrote on it. Assigning to it does
    /// nothing.
    public var node: Node {
        get { written.node(of: self) }
        set {}
    }

    /// A copy with one more modifier written on it.
    public func modified(_ change: (inout Node) -> Void) -> Self {
        var copy = self
        copy.written.write(change, on: Self.self)
        return copy
    }

    /// `picture` in the color written for the words; on a bar the bar draws its item's picture.
    private func tinted(_ picture: Image) -> Image {
        switch color {
        case nil: picture
        case .value(let color)?: picture.tint(color)
        case .state(let color)?: picture.tint(color)
        }
    }

    /// A copy with its words changed by `change`.
    private func words(_ change: (Text) -> Text) -> Self {
        var copy = self
        copy.words = change(words)
        return copy
    }

    /// Its words as a bar shows them: everything written on the label is written on its words, so each has the fate
    /// it has on a `Text` there - the bar's label's, left out by name, or refusing the item.
    /// Design: docs/design/views/builders.md#a-label-on-a-bar
    var barLabel: ToolbarLabel {
        var text = words
        text.node = written.landed(on: words.node)
        let unshown = (iconSize == nil ? [] : ["iconSize"]) + (iconSpacing == nil ? [] : ["iconSpacing"])
        return ToolbarLabel(text, named: "Label", leaving: unshown).picture(icon)
    }

    /// Where it stands on a bar, each part only where said: the pane of its sidebar view, the edge of the bar or its
    /// overflow - an entry nobody chooses there - and its order among the others, lower earlier.
    public func placement(
        _ pane: SidebarViewPane? = nil, at position: ToolbarPosition? = nil, order: Int? = nil
    ) -> ToolbarLabel {
        barLabel.placement(pane, at: position, order: order)
    }

    /// Whether it hides on a bar with its sidebar view's sidebar rather than move to the start of the detail's part
    /// while the sidebar is not shown.
    public func hidesWithSidebar(_ value: Bool) -> ToolbarLabel {
        barLabel.hidesWithSidebar(value)
    }
}

extension Label: PaddingElement, BorderElement {}

extension Label {
    /// The side of the square its picture stands in, in points: a platform's glyph is drawn to fit it and a picture
    /// is fitted in it; the platform's own size for a glyph and a picture's own for a file unless set.
    ///
    ///     Label("Inbox", icon: "inbox.png").iconSize(20)
    public func iconSize(_ value: Double) -> Self { with { $0.iconSize = .value(value) } }

    /// The same from a state, `$x`: the host sets each new value as it stands, and no view is built again.
    public func iconSize(_ state: Binding<Double>) -> Self { with { $0.iconSize = .state(state) } }

    /// The gap between its picture and its words, in points; 6 unless set.
    public func iconSpacing(_ value: Double) -> Self { with { $0.iconSpacing = .value(value) } }

    /// The same from a state, `$x`: the host sets each new value as it stands, and no view is built again.
    public func iconSpacing(_ state: Binding<Double>) -> Self { with { $0.iconSpacing = .state(state) } }

    /// A copy with `change` made to it.
    private func with(_ change: (inout Self) -> Void) -> Self {
        var copy = self
        change(&copy)
        return copy
    }
}

extension Label {
    /// The color its words are written in - an icon of the platform's before them drawn in it too, as a button's
    /// is; a picture of the application's keeps its own colors.
    public func textColor(_ value: Color) -> Self {
        var copy = words { $0.textColor(value) }
        copy.color = .value(value)
        return copy
    }

    /// The same from a state, `$x`: the host sets each new color as it stands, and no view is built again.
    public func textColor(_ state: Binding<Color>) -> Self {
        var copy = words { $0.textColor(state) }
        copy.color = .state(state)
        return copy
    }

    /// The font its words are set in: each part `value` says.
    public func font(_ value: Font) -> Self { words { $0.font(value) } }

    /// Its words' size from a state, `$x`: animated to each new size.
    public func font(size state: Binding<Double>) -> Self { words { $0.font(size: state) } }

    /// Its words' weight from a state, `$x`.
    public func font(weight state: Binding<FontWeight>) -> Self { words { $0.font(weight: state) } }

    /// Its words' step of the platform's type ramp from a state, `$x`.
    public func font(role state: Binding<TextRole>) -> Self { words { $0.font(role: state) } }

    /// Its words' slant and digits from a state, `$x`.
    public func font(attributes state: Binding<FontAttributes>) -> Self { words { $0.font(attributes: state) } }

    /// The size of its words, in points.
    public func fontSize(_ value: Double) -> Self { words { $0.fontSize(value) } }

    /// The size of its words from a state, `$x`.
    public func fontSize(_ state: Binding<Double>) -> Self { words { $0.fontSize(state) } }

    /// The family its words are drawn in, by name.
    public func fontFamily(_ value: String) -> Self { words { $0.fontFamily(value) } }

    /// Its words italic, condensed or the like.
    public func fontAttributes(_ value: FontAttributes) -> Self { words { $0.fontAttributes(value) } }

    /// The same from a state, `$x`.
    public func fontAttributes(_ state: Binding<FontAttributes>) -> Self { words { $0.fontAttributes(state) } }

    /// How heavy its words are drawn.
    public func fontWeight(_ value: FontWeight) -> Self { words { $0.fontWeight(value) } }

    /// The same from a state, `$x`.
    public func fontWeight(_ state: Binding<FontWeight>) -> Self { words { $0.fontWeight(state) } }

    /// The part its words play - a title, a caption - which the platform sizes them for.
    public func textRole(_ value: TextRole) -> Self { words { $0.textRole(value) } }

    /// The same from a state, `$x`.
    public func textRole(_ state: Binding<TextRole>) -> Self { words { $0.textRole(state) } }

    /// Whether its words grow and shrink with the size the user reads at.
    public func isFontAutoScalingEnabled(_ value: Bool) -> Self { words { $0.isFontAutoScalingEnabled(value) } }

    /// The same from a state, `$x`.
    public func isFontAutoScalingEnabled(_ state: Binding<Bool>) -> Self {
        words { $0.isFontAutoScalingEnabled(state) }
    }
}
