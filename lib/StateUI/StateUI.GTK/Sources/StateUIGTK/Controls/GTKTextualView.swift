// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// A box holding a `GtkLabel`: its words, wrapped at the width they are laid out at - the box's, or the frame they
/// stand in while the box travels, cut by the box - from its leading edge, in the look the tree gives them.
/// Design: docs/design/platforms/gtk/controls.md#words
@MainActor
class GTKTextualView: GTKPanelView {
    /// How the words look.
    private(set) var look = TextLook()

    /// The label's own words, and the runs shown in their place; nil while none are.
    private var ownText = ""
    private var runs: [TextRun]?

    /// The label the words are laid out in; assistive technology meets it as the element.
    let label: GTKWidget

    override init() {
        label = gtk_label_new(nil)!
        super.init()
        gtk_widget_set_parent(label, widget)
        setLines(breaking: .wordWrap, maximum: nil)
        gtk_label_set_xalign(label.opaque, 0)
        gtk_label_set_yalign(label.opaque, 0)
    }

    override var presentedControl: GTKWidget { label }

    /// The label's measure; while its words stand in a frame - or follow a traveling box - the box may stand
    /// narrower or shorter than them, cutting them: it asks no least - nor a baseline past it - and its words are as
    /// tall as they stand. Design: docs/design/platforms/gtk/controls.md#words
    override func measured(across: Bool, forSize: Int32) -> GTKMeasured? {
        guard framed != nil || followsTravelingBox else { return GTKMeasured.of(label, across: across, forSize: forSize) }
        // Its width asked for no height - a box shorter than its words asks below the label's own - its height for
        // the width it stands at.
        let laidOut = across ? -1 : GTKPixels.size(labelPlace(width: Double(forSize), height: 0).width, rounding: .up)
        var measured = GTKMeasured.of(label, across: across, forSize: laidOut)
        measured.least = 0
        measured.leastBaseline = min(measured.leastBaseline, 0)
        return measured
    }

    /// Whether the label follows its box while the box travels, cut by it, standing in no frame - a caption beside a
    /// picture: it asks no least meanwhile, and stands no narrower than its own.
    var followsTravelingBox = false {
        didSet { if followsTravelingBox != oldValue { gtk_widget_queue_resize(widget) } }
    }

    /// Where the label stands in a box `width` by `height`: in the words' frame while the box travels - the frame
    /// given in the box of `framedIn`, reaching past it as far as past the panel's own content, so words beside an
    /// arrow keep their part's room - no narrower than its own least while it follows the box, else the box.
    private func labelPlace(width: Double, height: Double) -> Rect {
        if let framed {
            let owner = framedIn ?? widget
            let box = GTKView.borderBox(of: owner)
            let inner = Size(width: Double(gtk_widget_get_width(widget)), height: Double(gtk_widget_get_height(widget)))
            return Rect(
                x: framed.x, y: framed.y,
                width: inner.width + framed.width - box.width, height: inner.height + framed.height - box.height)
        }
        guard followsTravelingBox else { return Rect(x: 0, y: 0, width: width, height: height) }
        let least = Double(GTKMeasured.of(label, across: true, forSize: -1).least)
        let across = max(width, least)
        let down = Double(GTKMeasured.of(label, across: false, forSize: GTKPixels.size(across, rounding: .up)).least)
        return Rect(x: 0, y: 0, width: across, height: max(height, down))
    }

    /// Lays the label out in the box, or in the words' frame while the box travels.
    override func allocate(width: Double, height: Double) {
        let place = labelPlace(width: width, height: height)
        var corner = graphene_point_t(x: Float(place.x), y: Float(place.y))
        gtk_widget_allocate(
            label, GTKPixels.size(place.width, rounding: .up), GTKPixels.size(place.height, rounding: .up), -1,
            gsk_transform_translate(nil, &corner))
    }

    /// The frame the words stand in while the box travels; the box cuts them meanwhile.
    private var framed: Rect?

    /// The widget whose box the words' frame is given in, the view filling its content - a button's, for its
    /// caption; nil for the view's own.
    var framedIn: GTKWidget?

    override var wordsFrame: Rect? {
        get { framed }
        set {
            guard newValue != framed else { return }
            framed = newValue
            gtk_widget_set_overflow(widget, newValue == nil ? GTK_OVERFLOW_VISIBLE : GTK_OVERFLOW_HIDDEN)
            gtk_widget_queue_resize(widget)
        }
    }

    override var takesWordsFrame: Bool { true }

    /// The label's own words, shown while it shows no runs.
    func setText(_ text: String) {
        ownText = text
        if runs == nil { gtk_label_set_text(label.opaque, text) }
        shownWordsChanged()
    }

    /// Runs of words shown in place of the label's own, each in its own look; nil shows its own words again.
    /// Design: docs/design/platforms/gtk/controls.md#runs-of-words
    func setRuns(_ runs: [TextRun]?) {
        // Shown without runs before, the label's own words stand already.
        guard runs != nil || self.runs != nil else { return }
        self.runs = runs
        gtk_label_set_text(label.opaque, runs.map { $0.map(\.text).joined() } ?? ownText)
        writeLook()
        shownWordsChanged()
    }

    override var shownWords: String? { text }

    /// The words the label shows now, read back from GTK.
    var text: String {
        String(cString: gtk_label_get_text(label.opaque))
    }

    /// The language the words are written in, which Pango sets them by; nil for the system's.
    private(set) var language: LanguageTag?

    /// Sets the words by the rules of `language`; nil, the system's.
    func setLanguage(_ language: LanguageTag?) {
        guard language != self.language else { return }
        self.language = language
        writeLook()
    }

    /// Changes how the words look.
    func setLook(_ change: (inout TextLook) -> Void) {
        change(&look)
        writeLook()
    }

    /// Writes the look on the words: the label's over all of them, or each run's over its own bytes.
    private func writeLook() {
        let list = pango_attr_list_new()!
        if let runs {
            var start: UInt32 = 0
            for run in runs {
                let end = start + UInt32(run.text.utf8.count)
                run.look.over(look).insert(into: list, from: start, to: end)
                start = end
            }
        } else {
            look.insert(into: list)
        }
        if let language, let pango = pango_language_from_string(language.identifier) {
            pango_attr_list_insert(list, pango_attr_language_new(pango))
        }
        gtk_label_set_attributes(label.opaque, list)
        pango_attr_list_unref(list)
    }

    /// How words too long for the width break, and how many lines show before they are cut (`LineBreak.lines`): a
    /// break that cuts them short keeps one line; wrapped words keep to `maximum` - nil or less than one for no
    /// limit - the last cut at its end.
    /// Design: docs/design/platforms/gtk/controls.md#words
    func setLines(breaking: LineBreak, maximum: Int?) {
        Self.setLines(of: label.opaque, breaking: breaking, maximum: maximum)
    }

    /// How `label`'s words break, and how many lines show before they are cut, as a Text's do.
    static func setLines(of label: OpaquePointer, breaking: LineBreak, maximum: Int?) {
        let lines = breaking.lines(maximum: maximum)
        let cut: PangoEllipsizeMode = switch breaking {
        case .noWrap: PANGO_ELLIPSIZE_NONE
        case .wordWrap, .characterWrap:
            breaking.endsWithEllipsis(maximum: maximum) ? PANGO_ELLIPSIZE_END : PANGO_ELLIPSIZE_NONE
        case .headTruncation: PANGO_ELLIPSIZE_START
        case .middleTruncation: PANGO_ELLIPSIZE_MIDDLE
        case .tailTruncation: PANGO_ELLIPSIZE_END
        }
        gtk_label_set_wrap(label, breaking.wraps ? 1 : 0)
        gtk_label_set_wrap_mode(label, breaking == .characterWrap ? PANGO_WRAP_CHAR : PANGO_WRAP_WORD_CHAR)
        gtk_label_set_ellipsize(label, cut)
        gtk_label_set_lines(label, breaking.wraps ? Int32(lines ?? -1) : -1)
    }

    /// Where the lines stand across the label: from its leading edge, in its middle, or at its trailing edge.
    func setAlignment(horizontal: TextAlignment) {
        let (share, justification): (Float, GtkJustification) = switch horizontal {
        case .start: (0, GTK_JUSTIFY_LEFT)
        case .center: (0.5, GTK_JUSTIFY_CENTER)
        case .end: (1, GTK_JUSTIFY_RIGHT)
        }
        gtk_label_set_xalign(label.opaque, share)
        gtk_label_set_justify(label.opaque, justification)
    }

    /// Whether the user can select the words and copy them.
    func setSelectable(_ selectable: Bool) {
        gtk_label_set_selectable(label.opaque, selectable ? 1 : 0)
    }

    /// Where the words stand down the label's height.
    func setAlignment(vertical: VerticalTextAlignment) {
        gtk_label_set_yalign(label.opaque, vertical == .top ? 0 : vertical == .center ? 0.5 : 1)
    }
}
