// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A Text: a `<span>` whose words wrap at the width it is given and keep their line breaks, or show runs of words,
/// each a `<span>` of its own look over the text's.
/// Design: docs/design/platforms/web/controls.md#words
@MainActor
final class WebTextView: WebDOMView, WebWordsView {
    /// The text's own words, shown where it holds no runs.
    private var words = ""

    /// A span for each run shown, in order; nil showing the text's own words.
    private var runs: [WebDOMView]?

    /// The runs the spans show, for the lines each takes from the text's look as it stands.
    private var shownRuns: [TextRun] = []

    /// The spans of the runs shown, in order.
    var runSpans: [WebDOMView] { runs ?? [] }

    /// The text's own spacing, lines' height and lines, as `setSpacing` was last given them.
    private var spacing = TextLook()

    init() {
        super.init(tag: "span")
        setLines(breaking: .wordWrap, maximum: nil)
        // Off unless said: set through the view's own, as an initializer runs no observer of its own property.
        ownSelection = "none"
    }

    /// Whether the user can select the words and copy them, as a platform's label lets them only where it says.
    var isSelectable = false {
        didSet { ownSelection = isSelectable ? "text" : "none" }
    }

    func setText(_ text: String) {
        words = text
        if runs == nil { WebRelay.setText(wordsNode, text) }
    }

    /// The element the words stand in: one of their own while their box travels, laid out in the frame the host layer
    /// gives them and cut by the box; else the text's own. Design: docs/design/platforms/web/controls.md#words
    private var framed: (frame: Rect, words: WebDOMView)?

    private var wordsNode: Int32 { framed?.words.node ?? node }

    override var takesWordsFrame: Bool { true }

    override var wordsFrame: Rect? {
        get { framed?.frame }
        set {
            guard newValue != framed?.frame else { return }
            guard let frame = newValue else { return unframe() }
            let inner = framed?.words ?? frameWords()
            framed = (frame, inner)
            let pixels: (Double) -> String = WebCSS.signedPixels
            let (start, end) = (padding?.start ?? 0, padding?.end ?? 0)
            let fromStart = isRightToLeft ? wordsBoxWidth - frame.x - frame.width : frame.x
            // Words exactly as wide as they are can break a line short in the browser: up to the next whole pixel.
            inner.style("width", pixels(max(0, (frame.width - start - end).rounded(.up))))
            inner.style("margin-inline-start", pixels(fromStart))
            inner.style("margin-block-start", pixels(frame.y))
        }
    }

    /// The words read out of their frame: their element as wide as the text, at its start.
    override func withOwnWords<Read>(_ read: () -> Read) -> Read {
        guard let inner = framed?.words else { return read() }
        let lifted = ["width", "margin-inline-start", "margin-block-start"]
        for name in lifted { WebRelay.setStyle(inner.node, name, nil) }
        defer { for name in lifted { WebRelay.setStyle(inner.node, name, inner.styled(name)) } }
        return read()
    }

    /// The padding the text was given, which its words' frame stands inside.
    private var padding: Insets?

    override func setPadding(_ padding: Insets?) {
        self.padding = padding
        super.setPadding(padding)
    }

    /// Moves the words into an element of their own, laid out as the text's own lines are, the box cutting them.
    private func frameWords() -> WebDOMView {
        let inner = WebDOMView(tag: "span")
        writeLines(on: inner)
        WebRelay.setText(node, "")
        WebRelay.insert(inner.node, into: node, at: 0)
        style("overflow", "hidden")
        framed = (Rect(x: 0, y: 0, width: 0, height: 0), inner)
        writeWords()
        return inner
    }

    /// The words back in the text's own element, nothing cut.
    private func unframe() {
        guard let inner = framed?.words else { return }
        framed = nil
        writeWords()
        WebRelay.detach(inner.node)
        inner.release()
        style("overflow", lineStyles.first { $0.0 == "overflow" }?.1)
    }

    /// Writes the words - the text's own, or its runs - in the element they stand in.
    private func writeWords() {
        guard let spans = runs else { return WebRelay.setText(wordsNode, words) }
        for (index, span) in spans.enumerated() { WebRelay.insert(span.node, into: wordsNode, at: index) }
    }

    /// Shows `runs` in place of the text's own words, each in its look over the text's `look`; nil to show the words
    /// again. A run held at its size within words that scale holds the text's size where it gives none.
    /// Design: docs/design/platforms/web/controls.md#runs-of-words
    func setRuns(_ shown: [TextRun]?, over look: TextLook) {
        guard let shown else {
            // Shown without runs before, the words stand already.
            guard let spans = runs else { return }
            for span in spans { span.release() }
            (runs, shownRuns) = (nil, [])
            writeSpacing()
            return WebRelay.setText(wordsNode, words)
        }
        if runs == nil { WebRelay.setText(wordsNode, "") }
        var spans = runs ?? []
        while spans.count > shown.count { spans.removeLast().release() }
        while spans.count < shown.count { spans.append(WebDOMView(tag: "span")) }
        for (index, (span, run)) in zip(spans, shown).enumerated() {
            WebRelay.insert(span.node, into: wordsNode, at: index)
            WebRelay.setText(span.node, run.text)
            var runLook = run.look
            runLook.scales = run.look.scales && look.scales
            if runLook.scales != look.scales, runLook.size == nil { runLook.size = look.size }
            for (name, value) in WebCSS.font(runLook) + WebCSS.spacing(runLook) where name != "text-decoration-line" {
                span.style(name, value)
            }
            span.style("background", WebCSS.fill(run.look.background))
        }
        (runs, shownRuns) = (spans, shown)
        writeSpacing()
    }

    /// How the words break: onto more lines at words or anywhere, or on one line, cut short where they do not
    /// fit - at their end, the one cut the page draws - and on how many lines at most.
    func setLines(breaking lineBreak: LineBreak, maximum: Int?) {
        lineStyles = WebCSS.lines(lineBreak, most: lineBreak.lines(maximum: maximum))
        for (name, value) in lineStyles { style(name, value) }
        guard let words = framed?.words else { return }
        writeLines(on: words)
        style("overflow", "hidden")
    }

    /// The text's lines on its words' own element, a block of the frame's width unless its lines are clamped.
    private func writeLines(on words: WebDOMView) {
        for (name, value) in lineStyles { words.style(name, value) }
        if lineStyles.first(where: { $0.0 == "display" })?.1 == nil { words.style("display", "block") }
    }

    /// How the text's lines break and how many show, as styles - its words' own element wears them too.
    private var lineStyles: [(String, String?)] = []

    func setAlignment(horizontal: TextAlignment) {
        style("text-align", horizontal == .center ? "center" : horizontal == .end ? "end" : nil)
    }

    /// Where the words stand down a box taller than they are.
    func setAlignment(vertical: VerticalTextAlignment) {
        style("align-content", vertical == .center ? "center" : vertical == .bottom ? "end" : nil)
    }

    func setSpacing(_ look: TextLook) {
        spacing = look
        writeSpacing()
    }

    /// The text's spacing on its own node, and its lines there too while it shows its own words - a line under a
    /// node is drawn under all it holds, which no run could take away, so runs take them each: a run's own, else the
    /// text's as they stand now, however they came - a description or a frame.
    /// Design: docs/design/platforms/web/controls.md#runs-of-words
    private func writeSpacing() {
        for (name, value) in WebCSS.spacing(spacing) {
            style(name, name == "text-decoration-line" && runs != nil ? nil : value)
        }
        for (span, run) in zip(runs ?? [], shownRuns) {
            span.style("text-decoration-line", WebCSS.decorationLines(run.look.over(spacing).decorations))
        }
    }

    override func release() {
        for span in runs ?? [] { span.release() }
        framed?.words.release()
        super.release()
    }
}
