// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// A `GtkLabel`: its words, wrapped at the width it is given, from its leading edge, in the look the tree gives them.
/// Design: docs/design/platforms/gtk/controls.md#words
@MainActor
class GTKTextualView: GTKView {
    /// How the words look.
    private(set) var look = TextLook()

    /// The label's own words, and the runs shown in their place; nil while none are.
    private var ownText = ""
    private var runs: [TextRun]?

    init() {
        super.init { _ in gtk_label_new(nil) }
        setLines(breaking: .wordWrap, maximum: nil)
        gtk_label_set_xalign(widget.opaque, 0)
        gtk_label_set_yalign(widget.opaque, 0)
    }

    /// The label's own words, shown while it shows no runs.
    func setText(_ text: String) {
        ownText = text
        if runs == nil { gtk_label_set_text(widget.opaque, text) }
        shownWordsChanged()
    }

    /// Runs of words shown in place of the label's own, each in its own look; nil shows its own words again.
    /// Design: docs/design/platforms/gtk/controls.md#runs-of-words
    func setRuns(_ runs: [TextRun]?) {
        // Shown without runs before, the label's own words stand already.
        guard runs != nil || self.runs != nil else { return }
        self.runs = runs
        gtk_label_set_text(widget.opaque, runs.map { $0.map(\.text).joined() } ?? ownText)
        writeLook()
        shownWordsChanged()
    }

    override var shownWords: String? { text }

    /// The words the label shows now, read back from GTK.
    var text: String {
        String(cString: gtk_label_get_text(widget.opaque))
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
        gtk_label_set_attributes(widget.opaque, list)
        pango_attr_list_unref(list)
    }

    /// How words too long for the width break, and how many lines show before they are cut (`LineBreak.lines`): a
    /// break that cuts them short keeps one line; wrapped words keep to `maximum` - nil or less than one for no
    /// limit - the last cut at its end.
    /// Design: docs/design/platforms/gtk/controls.md#words
    func setLines(breaking: LineBreak, maximum: Int?) {
        Self.setLines(of: widget.opaque, breaking: breaking, maximum: maximum)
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
        gtk_label_set_xalign(widget.opaque, share)
        gtk_label_set_justify(widget.opaque, justification)
    }

    /// Whether the user can select the words and copy them.
    func setSelectable(_ selectable: Bool) {
        gtk_label_set_selectable(widget.opaque, selectable ? 1 : 0)
    }

    /// Where the words stand down the label's height.
    func setAlignment(vertical: TextAlignment) {
        gtk_label_set_yalign(widget.opaque, vertical == .start ? 0 : vertical == .center ? 0.5 : 1)
    }
}
