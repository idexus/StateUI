// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// A TextEditor: a `GtkTextView` of wrapped lines, whose Enter starts a new one, in a `GtkScrolledWindow` -
/// growing with its words, or keeping a line's height and scrolling them.
/// Design: docs/design/platforms/gtk/controls.md#an-editor
@MainActor
final class GTKTextEditorView: GTKView, GTKTextInputView {
    var onTextChanged: ((String) -> Void)?

    /// What the editor does when its user moved the selection, and what of the selection the tree hears.
    /// Design: docs/design/platforms/gtk/controls.md#a-fields-selection
    var onSelectionChanged: ((TextSelection) -> Void)?
    private var selections = SelectionReports()
    var outlineClass: String?

    /// Whether the editor takes the height of its words.
    private(set) var growsWithText = false

    private let editor: GTKWidget
    private let placeholder: GTKWidget
    private var maximumLength: Int?
    private var textCase: TextCase?
    private var wordsClass: String?

    /// The class drawing the editor's box: an entry's, or none where it stands on a ground of its own.
    private var boxClass: String?

    init() {
        editor = gtk_text_view_new()
        placeholder = gtk_label_new(nil)
        super.init { _ in gtk_scrolled_window_new() }
        gtk_scrolled_window_set_child(widget.opaque, editor)
        gtk_scrolled_window_set_policy(widget.opaque, GTK_POLICY_NEVER, GTK_POLICY_AUTOMATIC)
        swapClass(&boxClass, to: GTKStyleSheet.editor)
        gtk_text_view_set_wrap_mode(view, GTK_WRAP_WORD_CHAR)
        gtk_text_view_set_left_margin(view, Self.margin.across)
        gtk_text_view_set_right_margin(view, Self.margin.across)
        gtk_text_view_set_top_margin(view, Self.margin.down)
        gtk_text_view_set_bottom_margin(view, Self.margin.down)

        for name in ["dim-label", Self.placeholderClass] { gtk_widget_add_css_class(placeholder, name) }
        gtk_widget_set_can_target(placeholder, 0)
        gtk_widget_set_visible(placeholder, 0)
        gtk_text_view_add_overlay(view, placeholder, Self.margin.across, 0)

        connectSignal(UnsafeMutableRawPointer(buffer), "changed", number: number) { _, data in
            MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKTextEditorView)?.changed() }
        }
        connectSignal(UnsafeMutableRawPointer(view), "preedit-changed", number: number) {
            (editor: UnsafeMutableRawPointer?, preedit: UnsafeMutableRawPointer?, _: gpointer?) in
            GTKShortcuts.preeditChanged(editor, preedit)
        }
        connectSelectionMark(UnsafeMutableRawPointer(buffer), number: number) { _, _, mark, data in
            MainActor.assumeIsolated {
                guard let editor = GTKView.find(viewNumber(data)) as? GTKTextEditorView,
                      mark == UnsafeMutableRawPointer(gtk_text_buffer_get_selection_bound(editor.buffer)) else { return }
                editor.selectionMoved()
            }
        }
        for property in ["cursor-position", "has-selection"] {
            connectNotify(UnsafeMutableRawPointer(buffer), property, number: number) { _, _, data in
                MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKTextEditorView)?.selectionMoved() }
            }
        }
        connectSignal(UnsafeMutableRawPointer(buffer), "insert-text", number: number) { buffer, place, words, bytes, data in
            MainActor.assumeIsolated {
                (GTKView.find(viewNumber(data)) as? GTKTextEditorView)?.inserting(words, bytes, at: place)
            }
        }
    }

    /// An editor given a ground of its own stands in it with no box of the theme's, as the platforms' editors draw none.
    /// Design: docs/design/platforms/gtk/controls.md#an-editor
    override func setBackground(_ value: MemberValue?) {
        super.setBackground(value)
        swapClass(&boxClass, to: value == nil ? GTKStyleSheet.editor : GTKStyleSheet.bareEditor)
    }

    /// The room between the editor's edge and its words: an entry's.
    private static let margin = (across: Int32(9), down: Int32(8))

    /// The class the placeholder wears, which a placeholder color's rule names.
    static let placeholderClass = "stateui-placeholder"

    private var view: UnsafeMutablePointer<GtkTextView> { editor.of() }
    private var buffer: UnsafeMutablePointer<GtkTextBuffer> { gtk_text_view_get_buffer(view) }

    var text: String {
        var start = GtkTextIter()
        var end = GtkTextIter()
        gtk_text_buffer_get_bounds(buffer, &start, &end)
        guard let words = gtk_text_buffer_get_text(buffer, &start, &end, 0) else { return "" }
        defer { g_free(words) }
        return String(cString: words)
    }

    /// The words stand in the editor's direction, the window that scrolls them in it too.
    override func setDirection(_ direction: GtkTextDirection) {
        super.setDirection(direction)
        gtk_widget_set_direction(editor, direction)
    }

    func setText(_ text: String) {
        guard text != self.text else { return }
        gtk_text_buffer_set_text(buffer, text, -1)
        var end = GtkTextIter()
        gtk_text_buffer_get_end_iter(buffer, &end)
        gtk_text_buffer_place_cursor(buffer, &end)
    }

    func setPlaceholder(_ placeholder: String?) {
        gtk_label_set_text(self.placeholder.opaque, placeholder ?? "")
        showPlaceholder()
    }

    func setMaximumLength(_ length: Int?) {
        maximumLength = length
    }

    func setTextCase(_ textCase: TextCase?) {
        self.textCase = textCase
    }

    func setBehavior(readOnly: Bool, hints: GtkInputHints, purpose: GtkInputPurpose) {
        gtk_text_view_set_editable(view, readOnly ? 0 : 1)
        gtk_text_view_set_input_hints(view, hints)
        gtk_text_view_set_input_purpose(view, purpose)
    }

    func setAlignment(_ alignment: TextAlignment) {
        gtk_text_view_set_justification(
            view, alignment == .start ? GTK_JUSTIFY_LEFT : alignment == .center ? GTK_JUSTIFY_CENTER : GTK_JUSTIFY_RIGHT)
    }

    func setWordsClass(_ name: String?) {
        swapClass(&wordsClass, to: name, on: editor)
        invalidateMeasure()
    }

    func setTabularDigits(_ tabular: Bool) {
        tabularDigits = tabular
        coverDigits()
    }

    /// Whether every digit stands as wide as the others.
    private var tabularDigits = false

    /// The tag laying digits of one width over the words, made the first time they ask for it.
    private var digitsTag: UnsafeMutablePointer<GtkTextTag>?

    /// Lays the digits' tag over all the words, or takes it off them: words typed take no tag of their own, so it is
    /// laid again as they change.
    private func coverDigits() {
        guard tabularDigits || digitsTag != nil else { return }
        var (start, end) = (GtkTextIter(), GtkTextIter())
        gtk_text_buffer_get_bounds(buffer, &start, &end)
        guard tabularDigits else { return gtk_text_buffer_remove_tag(buffer, digitsTag, &start, &end) }
        let tag = digitsTag ?? {
            let made = gtk_text_tag_new("stateui-digits")
            var features = GValue()
            g_value_init(&features, g_type_from_name("gchararray"))
            g_value_set_string(&features, "tnum 1")
            g_object_set_property(UnsafeMutablePointer<GObject>(OpaquePointer(made)), "font-features", &features)
            g_value_unset(&features)
            _ = gtk_text_tag_table_add(gtk_text_buffer_get_tag_table(buffer), made)
            g_object_unref(UnsafeMutableRawPointer(made))
            digitsTag = made
            return made
        }()
        gtk_text_buffer_apply_tag(buffer, tag, &start, &end)
    }

    /// Puts the caret `start` characters in and selects `length` from it, in the scalars GTK counts
    /// (`InputWordsArithmetic.scalarSelection`).
    func select(start: Int, length: Int) {
        var from = GtkTextIter()
        var to = GtkTextIter()
        let scalars = InputWordsArithmetic.scalarSelection(start: start, length: length, in: text)
        gtk_text_buffer_get_iter_at_offset(buffer, &from, Int32(clamping: scalars.start))
        gtk_text_buffer_get_iter_at_offset(buffer, &to, Int32(clamping: scalars.start + scalars.length))
        gtk_text_buffer_select_range(buffer, &to, &from)
        if ProgramWrite.isWriting { selections.applied(TextSelection(start: start, count: length), in: text) }
    }

    /// The editor's selection in the characters a reader counts, read off the scalars GTK counts.
    private var standingSelection: TextSelection {
        var (from, to) = (GtkTextIter(), GtkTextIter())
        _ = gtk_text_buffer_get_selection_bounds(buffer, &from, &to)
        let start = Int(gtk_text_iter_get_offset(&from))
        let stands = InputWordsArithmetic.characterSelection(
            scalarStart: start, length: Int(gtk_text_iter_get_offset(&to)) - start, in: text)
        return TextSelection(start: stands.start, count: stands.length)
    }

    /// GTK says the caret moved or a selection came or went - by the user's hand, by typing or by the program.
    private func selectionMoved() {
        guard let moved = selections.moved(
            to: standingSelection, in: text, writing: ProgramWrite.isWriting, composing: false)
        else { return }
        onSelectionChanged?(moved)
    }

    func setGrowsWithText(_ grows: Bool) {
        guard grows != growsWithText else { return }
        growsWithText = grows
        // Growing, it shows no scrollbar, whose length would hold it taller than its words; it still scrolls to its
        // caret where its room is shorter than they are.
        gtk_scrolled_window_set_policy(widget.opaque, GTK_POLICY_NEVER, grows ? GTK_POLICY_EXTERNAL : GTK_POLICY_AUTOMATIC)
        invalidateMeasure()
    }

    /// As wide as the room offered, its words wrapping in it; growing, as tall as they are, and not, as tall as a
    /// line of them, whatever it holds - the room its layout gives it is the room it scrolls in. Never shorter than
    /// GTK's least for its scrolled window: its scrollbar's length where it shows one.
    /// Design: docs/design/platforms/gtk/controls.md#an-editor
    override func measure(width: Double?, height: Double?) -> Size {
        let across = width?.rounded(.down) ?? super.measure(width: nil, height: nil).width
        // A width GTK cannot hold wraps no line: measured as at none.
        let pixels = GeometryArithmetic.pixels(across) ?? -1
        var least: Int32 = 0
        var words: Int32 = 0
        gtk_widget_measure(editor, GTK_ORIENTATION_VERTICAL, pixels, &least, &words, nil, nil)
        // A line at the least: a text view not laid out yet tells less than one.
        let own = growsWithText ? max(words, lineHeight) : lineHeight
        gtk_widget_measure(widget, GTK_ORIENTATION_VERTICAL, pixels, &least, &words, nil, nil)
        return Size(width: across, height: Double(max(own, least)))
    }

    /// One line of words in the editor's font, with the room above and below them.
    var lineHeight: Int32 {
        let layout = gtk_widget_create_pango_layout(editor, "X")
        defer { g_object_unref(layout.map(UnsafeMutableRawPointer.init)) }
        var height: Int32 = 0
        pango_layout_get_pixel_size(layout, nil, &height)
        return height + 2 * Self.margin.down
    }

    /// The words changed: the placeholder shown only while there are none, and the words handed on.
    private func changed() {
        showPlaceholder()
        coverDigits()
        onTextChanged?(text)
        guard !ProgramWrite.isWriting else { return selections.wordsWritten(text) }
        if let moved = selections.wordsTold(text, selection: standingSelection, composing: false) {
            onSelectionChanged?(moved)
        }
    }

    /// Words going in at `place`: in the editor's case, and where they would take the editor past its bound only the
    /// first characters that fit there (`InputWordsArithmetic.fitting`) - from a key, a paste and a program's write
    /// alike.
    private func inserting(_ words: UnsafePointer<CChar>?, _ bytes: Int32, at place: UnsafeMutablePointer<GtkTextIter>?) {
        guard let words, bytes > 0 else { return }
        let inserted = String(decoding: UnsafeRawBufferPointer(start: words, count: Int(bytes)), as: UTF8.self)
        guard let fitting = InputWordsArithmetic.fitting(
            inserted, beside: text, atScalar: place.map { Int(gtk_text_iter_get_offset($0)) }, in: textCase,
            toBound: maximumLength)
        else { return }
        g_signal_stop_emission_by_name(UnsafeMutableRawPointer(buffer), "insert-text")
        guard !fitting.isEmpty else { return }
        gtk_text_buffer_insert(buffer, place, fitting, -1)
    }

    private func showPlaceholder() {
        let label = gtk_label_get_text(placeholder.opaque).map { String(cString: $0) } ?? ""
        gtk_widget_set_visible(placeholder, gtk_text_buffer_get_char_count(buffer) == 0 && !label.isEmpty ? 1 : 0)
    }

    override func detach() {
        super.detach()
        onTextChanged = nil
        onSelectionChanged = nil
    }
}
