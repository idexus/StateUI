// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Words with a picture before them that nobody chooses - what a row holds, a section, a status: the face a button
/// shows, standing on its own.
///
///     Label("Home", icon: .home)
///
/// Among views StateUI composes it, its picture before its words in a row unless `.iconSide` stands it elsewhere; a
/// screen reader meets its words alone. In a `Picker` it says how a value shows. On
/// a page's bar it is the bar's own words with their picture, standing where `.placement` puts them, as an action
/// does:
///
///     VStack { Text("Inbox") }
///         .toolbar(.bottom) {
///             Label("Synced", icon: .refresh).placement(at: .start)
///         }
public struct Label: View {
    /// Who its two parts are as the side turns: a type of the label's own, which no identity of the application's equals.
    private enum Part: Hashable { case words, picture }

    /// Its words, with their look.
    private var words: Text

    /// Its picture; nil for a `Text` standing where a label is asked for (`PickerLabelBuilder`).
    private let icon: ImageSource?

    /// The side of the square its picture stands in; nil for the platform's own size.
    private var iconSize: Given<Double>?

    /// The gap between its picture and its words; nil for `spacing`.
    private var iconSpacing: Given<Double>?

    /// Which side of its words its picture stands on; nil where nothing says.
    private var iconSide: Given<IconSide>?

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
    public init(_ text: Binding<String>, icon: ImageSource) {
        words = Text(text)
        self.icon = icon
    }

    /// `text` where a label is asked for: words with no picture.
    init(wordsAlone text: Text) {
        words = text
        icon = nil
    }

    /// Its picture and its words, in a row or one under another as its side says, each in the middle of the other: before
    /// the words where nothing says. One over the other they stand in the middle of its width, as a tile's do.
    public var body: some View {
        // Built in page content alone: a bar makes its own of the words and never asks for it.
        if written.value(StyledElementContract.style.token) != nil {
            complain("A Label style applies on a bar. Set the font and color directly in page content.",
                     code: .unsupportedContext)
        }
        // The two keep who they are as the side turns: they change places, and neither is made again.
        let words = words.alignment(vertical: .center).id(Part.words)
        let picture = icon.map { picture($0).id(Part.picture) }
        let both: Stack = switch iconSide?.current ?? .automatic {
        case .automatic, .start: HStack { picture; words }
        case .end: HStack { words; picture }
        case .top: VStack { picture?.alignment(horizontal: .center); words.alignment(horizontal: .center) }
        case .bottom: VStack { words.alignment(horizontal: .center); picture?.alignment(horizontal: .center) }
        }
        switch iconSpacing {
        case nil: return both.spacing(Self.spacing)
        case .value(let gap)?: return both.spacing(gap)
        case .state(let gap)?: return both.spacing(gap)
        }
    }

    /// Its picture, which a screen reader leaves to its words, in its square where one is written.
    private func picture(_ icon: ImageSource) -> Image {
        let picture = tinted(Image(icon).accessibilityPresence(.hidden).alignment(vertical: .center))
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
        get {
            var content = written
            let key = StyledElementContract.style.token
            if content.value(key) != nil {
                content.write({ $0.properties[key] = nil }, on: Self.self)
            }
            return content.node(of: self)
        }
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
        // A bar stands an item's picture where its platform does.
        let sided = if case .value(.automatic)? = iconSide { false } else { iconSide != nil }
        let label = ToolbarLabel(text, author: Label.nodeType, leaving: squared + (sided ? ["iconSide"] : []))
        return icon.map(label.picture) ?? label
    }

    /// What it is as an option of a picker: its words, its picture and the side it stands on, which the picker shows its own
    /// way - whatever else is written on it left out, by name.
    /// Design: docs/design/views/controls.md#a-pickers-options
    var option: PickerOptionWritten {
        PickerOptionWritten(words, written: written.landed(on: words.node), icon: icon, side: iconSide, leaving: squared)
    }

    /// The square and the gap written for its picture, which only page content shows.
    private var squared: [String] {
        (iconSize == nil ? [] : ["iconSize"]) + (iconSpacing == nil ? [] : ["iconSpacing"])
    }
}

extension Label: PaddingElement, BorderElement {}

extension Label {
    /// Which side of its words its picture stands on: `.automatic`, the default, before them - and in a `Picker` where the
    /// platform's control puts one.
    ///
    ///     Label("Photos", icon: "photos.png").iconSide(.top)
    public func iconSide(_ value: IconSide) -> Self { with { $0.iconSide = .value(value) } }

    /// The same from a state, `$x`: the label is described again with each new side, and the body writing it is not.
    public func iconSide(_ state: Binding<IconSide>) -> Self { with { $0.iconSide = .state(state) } }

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

    /// Whether its words grow and shrink with the size the user reads at.
    public func isFontAutoScalingEnabled(_ value: Bool) -> Self { words { $0.isFontAutoScalingEnabled(value) } }

    /// The same from a state, `$x`.
    public func isFontAutoScalingEnabled(_ state: Binding<Bool>) -> Self {
        words { $0.isFontAutoScalingEnabled(state) }
    }
}

extension Label: ToolbarItem, BarWritten {
    var barItem: BarItem { barLabel.barItem }
}
