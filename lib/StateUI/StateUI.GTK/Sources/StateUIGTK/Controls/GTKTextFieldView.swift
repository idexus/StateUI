// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// A TextField: a `GtkEntry` on one line, whose words reach Swift as they change and whose Enter submits. The
/// words stand in the entry's `GtkText`, which the search field's entry holds too.
/// Design: docs/design/platforms/gtk/controls.md#a-field-and-its-words
@MainActor
class GTKTextFieldView: GTKView, GTKTextInputView {
    /// What the field does when its words change, handed all of them.
    var onTextChanged: ((String) -> Void)?
    var outlineClass: String?

    /// What the field does when its user moved the selection, and what of the selection the tree hears.
    /// Design: docs/design/platforms/gtk/controls.md#a-fields-selection
    var onSelectionChanged: ((TextSelection) -> Void)?
    private var selections = SelectionReports()

    /// What the field does when the user presses Enter in it.
    var onSubmitted: (() -> Void)?

    private var wordsClass: String?
    private var maximumLength: Int?
    private var textCase: TextCase?

    /// The caret and the selection the program put, which stand over the field's first focus; nil once that has
    /// passed or the user has changed the words.
    private var programCaret: (start: Int, length: Int)?

    convenience init() {
        self.init { gtk_entry_new() }
    }

    init(_ make: () -> GTKWidget?) {
        super.init { _ in make() }
        connect("changed") { _, data in
            MainActor.assumeIsolated {
                guard let view = GTKView.find(viewNumber(data)) as? GTKTextFieldView else { return }
                if !ProgramWrite.isWriting { view.programCaret = nil }
                view.onTextChanged?(view.text)
                view.wordsChanged()
            }
        }
        for property in ["cursor-position", "selection-bound"] {
            connectNotify(UnsafeMutableRawPointer(widget.opaque), property, number: number) { _, _, data in
                MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKTextFieldView)?.selectionMoved() }
            }
        }
        let focus = gtk_event_controller_focus_new()!
        connectSignal(UnsafeMutableRawPointer(focus), "enter", number: number) {
            (_: UnsafeMutableRawPointer?, data: gpointer?) in
            MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKTextFieldView)?.focused() }
        }
        gtk_widget_add_controller(widget, focus)
        connect("activate") { _, data in
            MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKTextFieldView)?.onSubmitted?() }
        }
        connectSignal(UnsafeMutableRawPointer(words), "preedit-changed", number: number) {
            (text: UnsafeMutableRawPointer?, preedit: UnsafeMutableRawPointer?, _: gpointer?) in
            GTKShortcuts.preeditChanged(text, preedit)
        }
        connectSignal(UnsafeMutableRawPointer(words), "insert-text", number: number) {
            (_: UnsafeMutableRawPointer?, typed: UnsafePointer<CChar>?, bytes: Int32, place: UnsafeMutablePointer<Int32>?,
             data: gpointer?) in
            MainActor.assumeIsolated {
                (GTKView.find(viewNumber(data)) as? GTKTextFieldView)?.inserting(typed, bytes, at: place)
            }
        }
    }

    private var editable: OpaquePointer { widget.opaque }

    /// The entry's own text widget: its words, their bound and what the input method is told.
    private var words: UnsafeMutablePointer<GtkText> { UnsafeMutablePointer(gtk_editable_get_delegate(editable)) }

    var text: String {
        String(cString: gtk_editable_get_text(editable))
    }

    func setText(_ text: String) {
        guard text != self.text else { return }
        gtk_editable_set_text(editable, text)
        gtk_editable_set_position(editable, -1)
    }

    func setPlaceholder(_ placeholder: String?) {
        self.placeholder = placeholder
        gtk_text_set_placeholder_text(words, placeholder)
        invalidateMeasure()
    }

    /// The words shown while there are none - which a field nothing sizes is at least as wide as.
    private var placeholder: String?

    /// GTK's entry, at least twenty digits and its placeholder wide in its font, with what the entry draws around
    /// its words (`FieldWidthArithmetic`); no wider than offered nor narrower than GTK's least.
    /// Design: docs/design/host/layout.md#a-fields-own-width
    override func measure(width: Double?, height: Double?) -> Size {
        let measured = super.measure(width: nil, height: height)
        var (least, natural): (Int32, Int32) = (0, 0)
        gtk_widget_measure(widget, GTK_ORIENTATION_HORIZONTAL, -1, &least, &natural, nil, nil)
        var (wordsLeast, wordsNatural): (Int32, Int32) = (0, 0)
        gtk_widget_measure(words.of(GtkWidget.self), GTK_ORIENTATION_HORIZONTAL, -1, &wordsLeast, &wordsNatural, nil, nil)
        let leastWords = FieldWidthArithmetic.leastWords(placeholder: placeholder).map { said -> Double in
            let layout = gtk_widget_create_pango_layout(words.of(GtkWidget.self), said)
            defer { g_object_unref(layout.map(UnsafeMutableRawPointer.init)) }
            var pixels: Int32 = 0
            pango_layout_get_pixel_size(layout, &pixels, nil)
            return Double(pixels)
        }
        let wide = FieldWidthArithmetic.width(own: Double(natural), measured: leastWords,
            chrome: Double(natural - wordsNatural))
        let across = width.map { max(Double(least), min(wide, $0.rounded(.down))) } ?? wide
        return Size(width: across, height: measured.height)
    }

    /// The most characters the words take. GTK's own bound counts code points, so the host cuts what goes in.
    func setMaximumLength(_ length: Int?) {
        maximumLength = length
    }

    /// The case the words stand in. GTK holds none, so the host turns what goes in into it.
    func setTextCase(_ textCase: TextCase?) {
        self.textCase = textCase
    }

    /// Words going in at `place`, a scalar's offset: in the field's case, and where they would take the field past its
    /// bound only the first characters that fit there (`InputWordsArithmetic.fitting`) - from a key, a paste and a
    /// program's write alike.
    private func inserting(_ typed: UnsafePointer<CChar>?, _ bytes: Int32, at place: UnsafeMutablePointer<Int32>?) {
        guard let typed else { return }
        let inserted = bytes < 0
            ? String(cString: typed) : String(decoding: UnsafeRawBufferPointer(start: typed, count: Int(bytes)), as: UTF8.self)
        guard let fitting = InputWordsArithmetic.fitting(
            inserted, beside: text, atScalar: place.map { Int($0.pointee) }, in: textCase, toBound: maximumLength)
        else { return }
        g_signal_stop_emission_by_name(UnsafeMutableRawPointer(words), "insert-text")
        guard !fitting.isEmpty else { return }
        gtk_editable_insert_text(OpaquePointer(words), fitting, -1, place)
    }

    /// Whether the words are shown or each hidden behind a dot.
    func setPassword(_ hidden: Bool) {
        gtk_text_set_visibility(words, hidden ? 0 : 1)
    }

    func setBehavior(readOnly: Bool, hints: GtkInputHints, purpose: GtkInputPurpose) {
        gtk_editable_set_editable(editable, readOnly ? 0 : 1)
        gtk_text_set_input_hints(words, hints)
        gtk_text_set_input_purpose(words, purpose)
    }

    func setAlignment(_ alignment: TextAlignment) {
        gtk_editable_set_alignment(editable, alignment == .start ? 0 : alignment == .center ? 0.5 : 1)
    }

    func setWordsClass(_ name: String?) {
        swapClass(&wordsClass, to: name)
    }

    func setTabularDigits(_ tabular: Bool) {
        let words = UnsafeMutablePointer<GtkText>(gtk_editable_get_delegate(editable))
        guard tabular else { return gtk_text_set_attributes(words, nil) }
        let list = pango_attr_list_new()
        defer { pango_attr_list_unref(list) }
        pango_attr_list_insert(list, pango_attr_font_features_new("tnum 1"))
        gtk_text_set_attributes(words, list)
    }

    /// Puts the caret `start` characters in and selects `length` from it, in the scalars GTK counts
    /// (`InputWordsArithmetic.scalarSelection`).
    func select(start: Int, length: Int) {
        if ProgramWrite.isWriting { programCaret = (start, length) }
        let scalars = InputWordsArithmetic.scalarSelection(start: start, length: length, in: text)
        gtk_editable_select_region(
            editable, Int32(clamping: scalars.start), Int32(clamping: scalars.start + scalars.length))
        if ProgramWrite.isWriting { selections.applied(TextSelection(start: start, count: length), in: text) }
    }

    /// The field's selection in the characters a reader counts, read off the scalars GTK counts.
    private var standingSelection: TextSelection {
        var (from, to): (Int32, Int32) = (0, 0)
        _ = gtk_editable_get_selection_bounds(editable, &from, &to)
        let stands = InputWordsArithmetic.characterSelection(scalarStart: Int(from), length: Int(to - from), in: text)
        return TextSelection(start: stands.start, count: stands.length)
    }

    /// GTK says the caret or the selection's other end moved - by the user's hand, by typing or by the program.
    private func selectionMoved() {
        guard let moved = selections.moved(
            to: standingSelection, in: text, writing: ProgramWrite.isWriting, composing: false)
        else { return }
        onSelectionChanged?(moved)
    }

    /// The words changed: the program's are told no more, the user's are followed by the selection after them.
    private func wordsChanged() {
        guard !ProgramWrite.isWriting else { return selections.wordsWritten(text) }
        if let moved = selections.wordsTold(text, selection: standingSelection, composing: false) {
            onSelectionChanged?(moved)
        }
    }

    /// The field took the focus: GNOME has selected its words whole, and the program's caret, where it put one,
    /// stands again - once.
    /// Design: docs/design/platforms/gtk/controls.md#a-field-and-its-words
    private func focused() {
        guard programCaret != nil else { return }
        GTKRuntime.afterLayout { [weak self] in
            guard let self, let caret = self.programCaret else { return }
            self.programCaret = nil
            ProgramWrite.perform { self.select(start: caret.start, length: caret.length) }
            self.programCaret = nil
        }
    }

    override func detach() {
        super.detach()
        onTextChanged = nil
        onSelectionChanged = nil
        onSubmitted = nil
    }
}

/// A SearchField: a `GtkSearchEntry` - its search icon, a button clearing it, and its Enter submitting - holding
/// its words as a field does.
/// Design: docs/design/platforms/gtk/controls.md#a-search-field
@MainActor
final class GTKSearchFieldView: GTKTextFieldView, BarHeldSearch {
    weak var holder: (any SearchHolding)?

    /// Told as the bar it stands on may stand it otherwise: it lets the keyboard go - true - or the program writes its
    /// words.
    var onStandingChanged: ((_ letsKeyboardGo: Bool) -> Void)?

    /// Whether it holds the keyboard.
    private(set) var holdsKeyboard = false

    init() {
        super.init { gtk_search_entry_new() }
        let focus = gtk_event_controller_focus_new()!
        connectSignal(UnsafeMutableRawPointer(focus), "enter", number: number) {
            (_: UnsafeMutableRawPointer?, data: gpointer?) in
            MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKSearchFieldView)?.keyboardEntered() }
        }
        connectSignal(UnsafeMutableRawPointer(focus), "leave", number: number) {
            (_: UnsafeMutableRawPointer?, data: gpointer?) in
            MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKSearchFieldView)?.keyboardLeft() }
        }
        gtk_widget_add_controller(widget, focus)
        // Escape ends a search on a bar, as in GNOME's search bar: its words go, and it lets the bar have its room.
        connect("stop-search") { _, data in
            MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKSearchFieldView)?.closeBarSearch() }
        }
    }

    override func setText(_ text: String) {
        super.setText(text)
        holder?.searchTurned()
        onStandingChanged?(false)
    }

    private(set) var outsidePress: OpaquePointer?

    isolated deinit {
        stopWatching()
    }

    private func keyboardEntered() {
        holdsKeyboard = true
        guard holder != nil, outsidePress == nil, let root = gtk_widget_get_root(widget) else { return }
        let click = gtk_gesture_click_new()!
        outsidePress = click
        g_object_ref(UnsafeMutableRawPointer(click))
        gtk_event_controller_set_propagation_phase(click, GTK_PHASE_CAPTURE)
        connectSignal(UnsafeMutableRawPointer(click), "pressed", number: number) { gesture, _, x, y, data in
            MainActor.assumeIsolated {
                guard let field = GTKView.find(viewNumber(data)) as? GTKSearchFieldView,
                      field.outsidePress == OpaquePointer(gesture) else { return }
                field.pressed(x: x, y: y)
            }
        }
        gtk_widget_add_controller(UnsafeMutablePointer<GtkWidget>(root), click)
    }

    private func pressed(x: Double, y: Double) {
        guard let root = gtk_widget_get_root(widget), let holder,
              let target = gtk_widget_pick(UnsafeMutablePointer<GtkWidget>(root), x, y, GTK_PICK_DEFAULT),
              target != widget, gtk_widget_is_ancestor(target, widget) == 0 else { return }
        let head = holder as? GTKPageBars
        guard head?.isSearchToggle(target) != true else { return }
        gtk_root_set_focus(root, nil)
        if text.isEmpty { head?.closeBarSearch() }
    }

    private func keyboardLeft() {
        holdsKeyboard = false
        stopWatching()
        onStandingChanged?(true)
    }

    private func stopWatching() {
        guard let outsidePress else { return }
        self.outsidePress = nil
        if let root = gtk_event_controller_get_widget(outsidePress) { GTKControllers.takeOff(outsidePress, from: root) }
        g_object_unref(UnsafeMutableRawPointer(outsidePress))
    }

    override func detach() {
        stopWatching()
        super.detach()
    }

    func makeCloseButton() -> GTKButtonView {
        let close = GTKButtonView(toggles: false)
        gtk_button_set_icon_name(close.widget.of(GtkButton.self), "window-close-symbolic")
        gtk_widget_set_tooltip_text(close.widget, CoreLink().chromeWords.close)
        gtk_widget_add_css_class(close.widget, "flat")
        g_object_bind_property(
            UnsafeMutableRawPointer(widget), "sensitive", UnsafeMutableRawPointer(close.widget), "sensitive",
            STATEUI_BINDING_SYNC_CREATE)
        close.onClicked = { [weak self] in self?.closeBarSearch() }
        return close
    }

    func closeBarSearch() {
        guard let holder else { return }
        if !text.isEmpty { gtk_editable_set_text(widget.opaque, "") }
        if holdsKeyboard, let root = gtk_widget_get_root(widget) { gtk_root_set_focus(root, nil) }
        (holder as? GTKPageBars)?.closeBarSearch()
        onStandingChanged?(true)
    }
}
