// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A Button: the browser's `<button>` holding its words and its picture beside them, its look the browser's own until
/// the application gives its box a fill, an outline or a shape.
/// Design: docs/design/platforms/web/controls.md#a-button
@MainActor
final class WebButtonView: WebDOMView, WebWordsView {
    var onClicked: () -> Void = {}

    private let words = WebDOMView(tag: "span")
    private var picture: WebImageView?
    private var text = ""

    /// The words shown before the tree's last ones, and those written last.
    private var formerText: String?
    private var written: String?

    /// How the button opens its menu; nil for a button holding none.
    private var menu: WebButtonMenu?

    init() {
        super.init(tag: "button")
        attribute("type", "button")
        attribute("class", "stateui-button")
        WebRelay.insert(words.node, into: node, at: 0)
        listen("click") { [weak self] in
            guard let self, menu?.takes() != true else { return }
            onClicked()
        }
    }

    /// Makes the button open its menu - by `open` - as `opening` says, `asked` answering the user's asking for a menu
    /// (`WebButtonMenu`).
    func holdMenu(_ opening: ResolvedButtonMenuOpening, open: @escaping () -> Void, asked: @escaping () -> Void) {
        menu = WebButtonMenu(on: self, opening, open: open, asked: asked)
    }

    /// Whether a button whose click opens its menu shows the `▾` saying so.
    func showsMenuArrow(_ shows: Bool) {
        attribute("data-bare", shows ? nil : "")
    }

    /// Whether the words stand beside the picture; out of sight, they name the button through the host layer's
    /// words (`AccessibilityDescription`).
    private var showsWords = true

    /// The button's words; new ones while some are held back show at once.
    func setText(_ text: String) {
        let former = self.text
        self.text = text
        if text != former, heldWords != nil {
            heldWords = nil
        } else {
            if text != former { formerText = former }
            showText()
        }
        showAlone()
    }

    /// The former words while new ones are held back, else the tree's.
    /// Design: docs/design/host/motion.md#words-on-the-way
    override func holdWords(_ holding: Bool) {
        if !holding { formerText = nil }
        showText()
    }

    private func showText() {
        let shown = heldWords == nil ? text : formerText ?? text
        guard shown != written else { return }
        written = shown
        WebRelay.setText(words.node, shown)
    }

    /// The picture alone where there is one and the words show not.
    private func showAlone() {
        attribute("data-alone", picture != nil && (text.isEmpty || !showsWords) ? "" : nil)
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
        if picture == nil { WebRelay.insert(shown.node, into: node, at: 0) }
        picture = shown
        shown.apply(picture: source, aspect: aspect)
        let room = PictureArithmetic.iconRoom(size)
        shown.style("width", room.flatMap { WebCSS.pixels($0.width) })
        shown.style("height", room.flatMap { WebCSS.pixels($0.height) })
        shown.style("flex", room == nil ? nil : "none")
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
        shown.style("scale", scale.map(WebCSS.number))
        let direction: String? = switch side {
        case .start: nil
        case .end: "row-reverse"
        case .top: "column"
        case .bottom: "column-reverse"
        }
        style("flex-direction", direction)
        style("gap", WebCSS.pixels(spacing ?? 8))
        showAlone()
    }

    /// A button is a button of itself.
    override var role: String? { nil }

    override var isControl: Bool { true }

    override func release() {
        menu?.release()
        picture?.release()
        words.release()
        super.release()
    }

    /// Whether the button takes presses - its arrow's with it.
    private(set) var isEnabled = true

    override func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        attribute("disabled", enabled ? nil : "")
    }

    /// The box the application draws in place of the browser's: its fill, its outline and its shape; with none of
    /// them, the browser's own button.
    func setBox(fill: MemberValue?, stroke: MemberValue?, lineWidth: Double?, shape: MemberValue?) {
        let box = WebBox(fill: fill, stroke: stroke, lineWidth: lineWidth, shape: shape, borderless: "none")
        setBox(box)
        if box.isDrawn, fill == nil { style("background", "transparent") }
    }
}
