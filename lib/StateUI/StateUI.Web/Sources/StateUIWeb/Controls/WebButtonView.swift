// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A Button: the browser's `<button>` holding its words and its picture beside them, its look the browser's own until
/// the application gives its box a fill, an outline or a shape. A split is two buttons standing as one - the button,
/// and its arrow beside it opening its menu - in an element wearing the box. One holding an address is the page's
/// own `<a href>` in either form, which the browser opens in a new tab; in a link's form it wears a link's look.
/// Design: docs/design/platforms/web/controls.md#a-button
@MainActor
final class WebButtonView: WebDOMView, WebWordsView {
    var onClicked: () -> Void = {}

    /// A split's button, beside its arrow; nil where the view is the button itself.
    private let inner: WebDOMView?

    /// A split's arrow: a button of its own beside the button, opening the split's menu; nil for any other button.
    let arrow: WebDOMView?

    /// The browser's button holding the words and the picture and taking the click.
    private var control: WebDOMView { inner ?? self }

    private let words = WebDOMView(tag: "span")
    private var picture: WebImageView?
    private var text = ""

    /// How the button opens its menu; nil for a button holding none.
    private var menu: WebButtonMenu?

    /// The layout its content stands in - a child of the button's own element - in place of its words and picture;
    /// nil for a button made for its words.
    /// Design: docs/design/platforms/web/controls.md#a-buttons-content
    let contentLayout: WebLayoutView?

    /// The form it is made in, and whether it is the page's `<a>`: a button holding an address as it is made.
    /// Design: docs/design/platforms/web/controls.md#a-link
    let kind: ButtonKind
    let anchors: Bool

    /// The address the tree gives it; nil for a button holding none.
    private var address: String?

    /// A button in the form `kind` says - an `<a>` where it `anchors` - or a split, its arrow beside it, which a
    /// split's view is made with, as the patch it is made from says; `holdsContent` makes it for the views it
    /// stands in place of its words.
    init(kind: ButtonKind = .button, anchors: Bool = false, split: Bool = false, holdsContent: Bool = false) {
        let anchors = anchors && !split
        self.kind = split ? .button : kind
        self.anchors = anchors
        inner = split ? WebDOMView(tag: "button") : nil
        arrow = split ? WebDOMView(tag: "button") : nil
        contentLayout = holdsContent ? WebLayoutView(arrangement: .single) : nil
        super.init(tag: split ? "span" : anchors ? "a" : "button")
        if let inner, let arrow {
            attribute("class", "stateui-split-button")
            WebRelay.insert(inner.node, into: node, at: 0)
            WebRelay.insert(arrow.node, into: node, at: 1)
            arrow.attribute("type", "button")
            arrow.attribute("class", "stateui-split-arrow")
            arrow.attribute("aria-haspopup", "menu")
            arrow.attribute("aria-label", ButtonMenu.arrowWords(for: .arrow))
        }
        if !anchors { control.attribute("type", "button") }
        control.attribute("class", self.kind == .link ? "stateui-button stateui-link" : "stateui-button")
        // A hand moving over a link is the tree's, not the browser's drag of its address.
        if anchors { attribute("draggable", "false") }
        // A button holding content stands its layout where its words would stand; the pointer on it is the button's.
        contentLayout?.setIgnoresInput(true)
        // A link's line and color are its words': holding content it says so, and its style draws neither.
        if contentLayout != nil, self.kind == .link { control.attribute("data-content", "") }
        WebRelay.insert((contentLayout ?? words).node, into: control.node, at: 0)
        control.listen("click") { [weak self] in
            guard let self else { return }
            // The host layer opens a link's address, as a launched one opens, in place of the browser's following - but
            // a fragment of the page's own, which the browser follows in place and the page hears as its link.
            if self.anchors, !self.leadsIntoThePage { WebRelay.takeEvent() }
            guard isEnabled, menu?.takes() != true else { return }
            onClicked()
        }
        writeRole()
    }

    /// The address it stands for: the page's own where the button can be chosen, the host layer opens it as it is
    /// chosen (`HostAddress`) and the page may open it (`WebFileToolkit.launches`); none leaves a link no address.
    func setAddress(_ address: String?) {
        self.address = address
        showAddress()
    }

    private func showAddress() {
        guard anchors else { return }
        let opened = address.flatMap {
            leadsIntoThePage || HostAddress.namesItsScheme($0) && WebFileToolkit.launches($0) ? $0 : nil
        }
        attribute("href", isEnabled ? opened : nil)
    }

    /// Whether the address is a fragment of the page's own - the application's link on the Web.
    /// Design: docs/design/platforms/web/runtime.md#a-link-into-the-page
    private var leadsIntoThePage: Bool { address?.first == "#" }

    /// The padding the application writes: around a split's words and arrow as around a plain button's - its start
    /// before the words, its end after the arrow, its top and bottom on both parts, every point of the box a part's;
    /// the gap from the words to the arrow's line stays its own.
    override func setPadding(_ padding: Insets?) {
        WebButtonBox.tellPadding(padding, to: inner ?? self)
        guard let inner, let arrow else { return super.setPadding(padding) }
        let sides = Dictionary(uniqueKeysWithValues: WebCSS.sides(padding).map { ($0.side, $0.length) })
        for side in ["inline-start", "block-start", "block-end"] { inner.style("padding-\(side)", sides[side] ?? nil) }
        for side in ["inline-end", "block-start", "block-end"] { arrow.style("padding-\(side)", sides[side] ?? nil) }
    }

    /// Whether the button submits its page's form - the main action's - rather than standing alone.
    func setSubmits(_ submits: Bool) {
        control.attribute("type", submits ? "submit" : "button")
    }

    /// The keys the page holds for the button, as assistive technology is told them; nil for none.
    func setShortcut(_ spelled: String?) {
        control.attribute("aria-keyshortcuts", spelled)
    }

    /// Makes the button open its menu - by `open` - as `opening` says, `asked` answering the user's asking for a menu
    /// (`WebButtonMenu`).
    func holdMenu(_ opening: MenuOpening, open: @escaping () -> Void, asked: @escaping () -> Void) {
        menu = WebButtonMenu(on: self, opening, open: open, asked: asked)
    }

    /// Whether a button whose click opens its menu shows the `▾` saying so.
    func showsMenuArrow(_ shows: Bool) {
        attribute("data-bare", shows ? nil : "")
    }

    /// Whether the words stand beside the picture; out of sight, they name the button through the host layer's
    /// words (`AccessibilityDescription`).
    private var showsWords = true

    /// The button's words, shown at once: while its box travels they stand in the frame the host layer gives them.
    func setText(_ text: String) {
        // A button holding content stands it in place of its words, which the host layer names it by.
        if text != self.text, contentLayout == nil { WebRelay.setText(words.node, text) }
        self.text = text
        showAlone()
    }

    /// The frame its words stand in while its box travels, in its own coordinates; nil as it stands.
    private var framedWords: Rect?

    /// The frame widens the row's room by what it reaches past the box, at the row's two ends, the button standing
    /// the words in its middle and cutting them. Design: docs/design/platforms/web/controls.md#a-button
    override var wordsFrame: Rect? {
        get { framedWords }
        set {
            let newValue = takesWordsFrame ? newValue : nil
            guard newValue != framedWords else { return }
            framedWords = newValue
            // Words given exactly their own width can break a line short in the browser: a pixel more.
            wordsReach = newValue.map { WebCSS.signedPixels(-($0.width - wordsBoxWidth + 1) / 2) }
            WebRelay.setStyle(control.node, "--stateui-words-reach", wordsReach)
            WebRelay.setStyle(control.node, "overflow", newValue == nil ? control.styled("overflow") : "hidden")
        }
    }

    /// How far the row reaches past the box at each end while the words stand in their frame.
    private var wordsReach: String?

    /// The words read out of their frame: the row reaching nowhere past the box.
    override func withOwnWords<Read>(_ read: () -> Read) -> Read {
        guard wordsReach != nil else { return read() }
        WebRelay.setStyle(control.node, "--stateui-words-reach", nil)
        defer { WebRelay.setStyle(control.node, "--stateui-words-reach", wordsReach) }
        return read()
    }

    /// Words beside a picture, or content, stand in none: they follow the box.
    override var takesWordsFrame: Bool { contentLayout == nil && picture == nil }

    /// Words beside a picture follow the box while its place travels, the box cutting them.
    override func travels(to destination: Rect?) {
        guard picture != nil, contentLayout == nil else { return }
        WebRelay.setStyle(control.node, "overflow", destination == nil ? control.styled("overflow") : "hidden")
    }

    /// The picture was found under none of its names: it stands nowhere, and the words show.
    private func pictureNotFound() {
        picture?.release()
        picture = nil
        showsWords = true
        showAlone()
    }

    /// The picture alone where there is one and the words show not.
    private func showAlone() {
        control.attribute("data-alone", picture != nil && (text.isEmpty || !showsWords) ? "" : nil)
    }

    /// How the words break across lines and where they stop; nil for one line, the browser's own.
    func setLines(_ lineBreak: LineBreak?) {
        let breaking = lineBreak ?? .noWrap
        for (name, value) in WebCSS.lines(breaking, most: breaking.lines(maximum: nil)) { words.style(name, value) }
    }

    /// The picture beside the words - before them, after, above or below, `spacing` apart, 8 where nil - or alone,
    /// filling the button as `aspect` says, where the words show not; in a square `size` across where one is written,
    /// a platform icon's drawing filling it and its margin standing past it (`WebIcons.liveArea`); none shows the
    /// words alone.
    func setIcon(
        _ source: ImageSource?, side: IconSide, spacing: Double?, size: Double? = nil, aspect: ContentMode,
        showsWords: Bool
    ) {
        self.showsWords = showsWords
        guard let source = HostPicture(source, dark: false) else {
            picture?.release()
            picture = nil
            showAlone()
            return
        }
        let shown = picture ?? WebImageView()
        if picture == nil { WebRelay.insert(shown.node, into: control.node, at: 0) }
        picture = shown
        wordsFrame = nil
        // A file found under none of its names stands nowhere: the words stand in its place.
        shown.onNotFound = { [weak self] in self?.pictureNotFound() }
        shown.apply(picture: source, aspect: aspect)
        Self.place(shown, source: source, size: size)
        Self.stand(in: control, side: side, spacing: spacing)
        showAlone()
    }

    /// Stands `picture` in the square `size` across where one is written - a platform icon's drawing filling it and
    /// its margin standing past it (`WebIcons.liveArea`) - at its own size else: a `Button`'s and a toggle's button's.
    static func place(_ picture: WebImageView, source: HostPicture, size: Double?) {
        let room = PictureArithmetic.iconRoom(size)
        picture.style("width", room.flatMap { WebCSS.pixels($0.width) })
        picture.style("height", room.flatMap { WebCSS.pixels($0.height) })
        picture.style("flex", room == nil ? nil : "none")
        // The button lays out the square; the canvas is drawn larger about its middle.
        let canvas = room.map { room in
            PictureArithmetic.iconCanvas(
                for: source, in: Rect(x: 0, y: 0, width: room.width, height: room.height), live: WebIcons.liveArea)
        }
        let scale: Double? = if let canvas, let room, room.width > 0, canvas.width != room.width {
            canvas.width / room.width
        } else {
            nil
        }
        picture.style("scale", scale.map(WebCSS.number))
    }

    /// Stands a button's picture on `side` of its words in `control`, `spacing` apart - 8 where nil.
    static func stand(in control: WebDOMView, side: IconSide, spacing: Double?) {
        let direction: String? = switch side {
        case .automatic, .start: nil
        case .end: "row-reverse"
        case .top: "column"
        case .bottom: "column-reverse"
        }
        control.style("flex-direction", direction)
        control.style("gap", WebCSS.pixels(spacing ?? 8))
        // A strut stands beside them on a touch screen, taking no gap; picture over words are tall enough without.
        control.style("--stateui-gap", WebCSS.pixels(spacing ?? 8))
        control.style("--stateui-strut", side == .top || side == .bottom ? "none" : nil)
    }

    /// A button is a button of itself and the page's link a link; the browser's button in a link's form says so.
    override var role: String? { kind == .link && !anchors ? "link" : nil }

    override var isControl: Bool { true }

    /// A split's button names it, and bears its role - the element around the two none, so both stay met.
    override var named: WebDOMView { control }

    override var roleBearer: WebDOMView { control }

    override func release() {
        menu?.release()
        picture?.release()
        contentLayout?.release()
        words.release()
        inner?.release()
        arrow?.release()
        super.release()
    }

    /// Whether the button takes presses - its arrow's with it.
    private(set) var isEnabled = true

    override func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        // The page's link takes no `disabled`: it says so to assistive technology and keeps no address.
        if anchors {
            super.setEnabled(enabled)
            showAddress()
        } else {
            for part in [control, arrow].compactMap({ $0 }) { part.attribute("disabled", enabled ? nil : "") }
        }
    }

    /// The box the application draws in place of the browser's: its fill, its outline and its shape; with none of
    /// them, the browser's own button.
    func setBox(fill: MemberValue?, stroke: MemberValue?, lineWidth: Double?, shape: MemberValue?) {
        let box = WebButtonBox.paint(self, fill: fill, stroke: stroke, lineWidth: lineWidth, shape: shape)
        // A split's two buttons bare while the application draws the box around them.
        if inner != nil { attribute("data-boxed", box.isDrawn ? "" : nil) }
    }
}
