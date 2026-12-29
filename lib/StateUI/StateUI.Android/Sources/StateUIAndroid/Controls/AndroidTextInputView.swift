// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// A TextField, a SearchField or a TextEditor: an `android.widget.EditText` on one line or several, whose typing
/// reaches Swift through its `StateUIListener`.
/// Design: docs/design/platforms/android/controls.md#a-field-and-its-words
@MainActor
final class AndroidTextInputView: AndroidTextualView, BarHeldSearch {
    weak var holder: (any SearchHolding)?

    /// A bar's search takes input as its magnifier does.
    override func setEnabled(_ enabled: Bool) {
        super.setEnabled(enabled)
        holder?.searchTurned()
    }

    /// The view's click is its own - its caret's - which a press on it leaves be.
    override var ownsClick: Bool { true }

    /// Which of the three the field is.
    enum Kind {
        /// One line, its return key submitting it.
        case field

        /// One line, its return key captioned for a search.
        case search

        /// Several lines, its return key starting a new one.
        case editor
    }

    /// Which of the three the field is.
    let kind: Kind

    /// What the field does when the user changes its words, handed all of them.
    var onTextChanged: ((String) -> Void)?

    /// What the field does when its user moved the selection, and what of the selection the tree hears.
    /// Design: docs/design/platforms/android/controls.md#a-fields-selection
    var onSelectionChanged: ((TextSelection) -> Void)?
    private var selections = SelectionReports()

    /// What the field does when the user submits it.
    var onSubmitted: (() -> Void)?

    /// Whether the field's return - Done, Go or Search - takes the keyboard down (`InputTraits.takesKeyboardDown`).
    private(set) var returnTakesKeyboardDown = false

    /// The user submitted the field: it says so, and a return that ends the typing takes the keyboard down, the
    /// focus with it, as `window.hideOnScreenKeyboard()` does - Android's own field does so for Done alone.
    /// Design: docs/design/types/keyboard.md#the-keyboard-down
    func submitted() {
        onSubmitted?()
        guard returnTakesKeyboardDown else { return }
        _ = Java.callStaticBool(JavaAPI.environment, JavaAPI.hideKeyboard, .object(reference))
    }

    /// The most characters the user can type; nil for no bound.
    var maximumLength: Int?

    /// The case the field holds its words in; nil for as they are typed.
    var textCase: TextCase?

    private(set) var isPassword = false

    /// Whether the user can only read and select the words.
    private(set) var isReadOnly = false

    /// What the field's keyboard and its checking of the words do.
    private var traits = InputTraits(spellChecked: true, predicted: true, purpose: nil)
    private var madeHintColors: JavaObject?

    init(_ kind: Kind = .field) {
        self.kind = kind
        super.init { number in
            Java.new(JavaAPI.textInput, JavaAPI.newTextInput, .object(AndroidRuntime.context), .long(number))
        }
        applyInputType()
        switch kind {
        case .field, .search:
            setReturnKey(nil)
        case .editor:
            Java.call(
                reference, JavaAPI.setGravity,
                .int(AndroidViewConstants.gravity(across: .start) | AndroidViewConstants.gravity(down: .top)))
            Java.call(reference, JavaAPI.setHorizontallyScrolling, .bool(false))
            setGrows(false)
        }
        listen(JavaAPI.addTextChangedListener, JavaAPI.setOnEditorActionListener)
    }

    /// The field's kind of input: the keys its traits pick, one line or several, hiding what is typed.
    private var inputType: Int32 {
        traits.inputType(password: isPassword, multiLine: kind == .editor)
    }

    // MARK: - Its box

    /// The field's ground and the outline and shape the tree gives it: drawn as a shape in place of the theme's
    /// underline where it outlines or shapes the field, else the ground alone over it.
    private var box: (fill: MemberValue?, stroke: MemberValue?, width: Double?, shape: AndroidShapeDrawable.Shape) =
        (nil, nil, nil, .rectangle)

    /// The shape its box is drawn in; nil while the theme's look or a plain ground shows.
    private var drawnBox: AndroidShapeDrawable?

    override func setBackground(_ value: MemberValue?) {
        box.fill = value
        drawBox()
    }

    /// The field's outline and shape, the width in points and one where none is said.
    /// Design: docs/design/platforms/android/controls.md#a-fields-outline
    func setOutline(stroke: MemberValue?, width: Double?, shape: MemberValue?) {
        (box.stroke, box.width, box.shape) = (stroke, width, AndroidShapeDrawable.Shape(container: shape))
        drawBox()
    }

    private func drawBox() {
        let ownFrame = BoxArithmetic.keepsPlatformOutline(stroke: box.stroke, width: box.width)
        guard !ownFrame || box.stroke != nil || box.shape != .rectangle else {
            drawnBox = nil
            return super.setBackground(box.fill)
        }
        let shape = AndroidShapeDrawable()
        shape.setStroke(box.stroke, width: box.width, density: density)
        shape.setShape(box.shape, density: density)
        shape.setFill(box.fill)
        drawnBox = shape
        if let size = placedSize { shape.fit(width: size.width, height: size.height) }
        showBackground(shape.object)
    }

    override func sized(width: Int32, height: Int32) {
        drawnBox?.fit(width: width, height: height)
        keepScroll(within: height)
    }

    /// An editor placed taller keeps no more scroll than its words leave: Android keeps the scroll a shorter box
    /// took to show the caret, and the first lines would stay above the top with nothing left to scroll.
    private func keepScroll(within height: Int32) {
        let scrolled = Java.callInt(reference, JavaAPI.getScrollY)
        guard scrolled > 0, let layout = Java.callObject(reference, JavaAPI.getTextLayout) else { return }
        let lines = Java.callInt(layout, JavaAPI.textLayoutHeight)
        Java.release(local: layout)
        let top = Java.callInt(reference, JavaAPI.getCompoundPaddingTop)
        let words = lines + top + Java.callInt(reference, JavaAPI.getCompoundPaddingBottom)
        let most = max(0, words - height)
        guard scrolled > most else { return }
        Java.call(reference, JavaAPI.scrollTo, .int(Java.callInt(reference, JavaAPI.getScrollX)), .int(most))
    }

    /// The outline and the shape its box is drawn with, while it draws one; nil while the theme's look shows.
    var drawnOutline: (stroke: MemberValue?, width: Double, shape: AndroidShapeDrawable.Shape)? {
        drawnBox == nil ? nil : (box.stroke, BoxArithmetic.outlineWidth(stroke: box.stroke, width: box.width), box.shape)
    }

    /// What the field's keyboard and its checking of the words do; the words and their weight stay.
    func setTraits(_ traits: InputTraits) {
        guard traits != self.traits else { return }

        self.traits = traits
        applyInputType()
        applyTypeface()
    }

    /// What the keyboard's return key does; nil for the kind's own - one that ends the typing, or a search.
    func setReturnKey(_ key: SubmitLabel?) {
        // EditorInfo.IME_ACTION_DONE, _GO, _SEARCH, _SEND and _NEXT. The platform's own return ends the typing as
        // Done does, the keyboard going down; left unspecified, the keyboard may offer a Next of its own, which moves
        // nothing here. Design: docs/design/types/keyboard.md#the-keyboard-down
        let label = InputTraits.submitLabel(key, searching: kind == .search)
        returnTakesKeyboardDown = InputTraits.takesKeyboardDown(label)
        let action: Int32 = switch label {
        case .automatic: 6
        case .go: 2
        case .search: 3
        case .send: 4
        case .next: 5
        case .done: 6
        }
        Java.call(reference, JavaAPI.setImeOptions, .int(action))
    }

    /// Whether an editor grows as its words do: one that does not is exactly a line tall where nothing gives it
    /// room, whatever its words (`measure`), and shows and scrolls every line within the room it is given - no
    /// `maxLines`, which would hold a taller room's lines back.
    func setGrows(_ grows: Bool) {
        self.grows = grows
    }

    /// Whether the editor grows as its words do.
    private var grows = true

    /// An editor that does not grow stands a line tall - a line laid out alone, whatever its words hold - where
    /// the tree states no height: Android's layout gives the first of several lines less than a line alone.
    /// Design: docs/design/platforms/android/controls.md#an-editor-a-line-tall
    override func measure(width: Int32, height: Int32) -> (width: Int32, height: Int32) {
        let measured = super.measure(width: width, height: height)
        guard kind == .editor else { return (leastWidth(own: measured.width, width), measured.height) }
        guard !grows, AndroidViewConstants.mode(height) != AndroidViewConstants.exactly else { return measured }

        let line = Java.frame { () -> Int32 in
            guard let paint = Java.callObject(reference, JavaAPI.getPaint),
                  let metrics = Java.callObject(paint, JavaAPI.getFontMetricsInt)
            else { return 0 }
            return Java.callBool(reference, JavaAPI.getIncludeFontPadding)
                ? Java.int(metrics, JavaAPI.metricsBottom) - Java.int(metrics, JavaAPI.metricsTop)
                : Java.int(metrics, JavaAPI.metricsDescent) - Java.int(metrics, JavaAPI.metricsAscent)
        }
        let tall = line + Java.callInt(reference, JavaAPI.getCompoundPaddingTop)
            + Java.callInt(reference, JavaAPI.getCompoundPaddingBottom)
        let bounded = AndroidViewConstants.mode(height) == AndroidViewConstants.atMost ? min(tall, AndroidViewConstants.size(height)) : tall
        return (measured.width, bounded)
    }

    /// Writes the words where they differ from the field's, with the caret after them.
    override func setText(_ text: String) {
        guard text != self.text else { return }

        ProgramWrite.perform {
            super.setText(text)
            let end = Int32(text.utf16.count)
            Java.call(reference, JavaAPI.setSelection, .int(end), .int(end))
        }
        selections.wordsWritten(text)
        holder?.searchTurned()
    }

    /// The field's selection in the characters a reader counts, read off the platform's own.
    private var standingSelection: TextSelection {
        let start = Int(Java.callInt(reference, JavaAPI.getSelectionStart))
        let end = Int(Java.callInt(reference, JavaAPI.getSelectionEnd))
        return characters(from: start, to: end)
    }

    private func characters(from start: Int, to end: Int) -> TextSelection {
        let selection = InputWordsArithmetic.characterSelection(
            utf16Start: max(0, min(start, end)), length: abs(end - start), in: text)
        return TextSelection(start: selection.start, count: selection.length)
    }

    /// The platform says the selection moved to the units from `start` to `end`.
    func selectionMoved(from start: Int, to end: Int, composing: Bool) {
        guard let moved = selections.moved(
            to: characters(from: start, to: end), in: text, writing: ProgramWrite.isWriting, composing: composing)
        else { return }
        onSelectionChanged?(moved)
    }

    /// The user changed the words: held in the field's case within `maximumLength` (`InputWordsArithmetic.held`) - as
    /// typed while an input method is `composing` them - then handed on.
    func typed(_ text: String, composing: Bool) {
        guard !ProgramWrite.isWriting else { return }

        var kept = text
        if let held = InputWordsArithmetic.held(text, in: textCase, toBound: maximumLength, composing: composing) {
            kept = held
            ProgramWrite.perform { setText(kept) }
        }
        onTextChanged?(kept)
        if let moved = selections.wordsTold(kept, selection: standingSelection, composing: composing) {
            onSelectionChanged?(moved)
        }
    }

    /// How wide a one-line field asks to be where nothing sizes it - its placeholder, or twenty digits, in its
    /// paint, with its padding - where Android's own asks for less; within what `width` allows.
    /// Design: docs/design/host/layout.md#a-fields-own-width
    private func leastWidth(own: Int32, _ width: Int32) -> Int32 {
        guard AndroidViewConstants.mode(width) != AndroidViewConstants.exactly else { return own }
        let (measured, chrome) = Java.frame { () -> ([Double], Double) in
            guard let paint = Java.callObject(reference, JavaAPI.getPaint) else { return ([], 0) }
            let measured = FieldWidthArithmetic.leastWords(placeholder: placeholder).map { words -> Double in
                let string = Java.string(words)
                defer { Java.release(local: string) }
                return Double(Java.callFloat(paint, JavaAPI.measureText, .object(string))).rounded(.up)
            }
            let padding = Java.callInt(reference, JavaAPI.getCompoundPaddingLeft)
                + Java.callInt(reference, JavaAPI.getCompoundPaddingRight)
            return (measured, Double(padding))
        }
        let least = AndroidPixels.size(FieldWidthArithmetic.width(own: Double(own), measured: measured, chrome: chrome),
            rounding: .up)
        return AndroidViewConstants.mode(width) == AndroidViewConstants.atMost ? min(least, AndroidViewConstants.size(width)) : least
    }

    /// The words shown while there are none - which a field nothing sizes is at least as wide as.
    private var placeholder: String?

    /// The words shown while there are none.
    func setPlaceholder(_ placeholder: String?) {
        self.placeholder = placeholder
        let hint = placeholder.flatMap(Java.string)
        Java.call(reference, JavaAPI.setHint, .object(hint))
        Java.release(local: hint)
    }

    /// The placeholder's color; nil puts back the platform's.
    func setPlaceholderColor(_ color: MemberValue?) {
        if madeHintColors == nil {
            madeHintColors = JavaObject(Java.callObject(reference, JavaAPI.getHintTextColors)!)
        }

        if let argb = color.flatMap(Self.argb) {
            Java.call(reference, JavaAPI.setHintTextColor, .int(argb))
        } else {
            Java.call(reference, JavaAPI.setHintTextColors, .object(madeHintColors!.reference))
        }
    }

    /// Where the words and the placeholder stand across the field; down, they stay where the kind stands them.
    func setAlignment(_ alignment: TextAlignment) {
        let down = Java.callInt(reference, JavaAPI.getGravity) & ~AndroidViewConstants.acrossGravity
        Java.call(reference, JavaAPI.setGravity, .int(AndroidViewConstants.gravity(across: alignment) | down))
    }

    /// Hides what is typed, or shows it; the words and their weight stay.
    func setPassword(_ password: Bool) {
        guard password != isPassword else { return }

        isPassword = password
        applyInputType()
        applyTypeface()
    }

    /// Lets the user only read and select the words, or edit them again: a field read only takes no key and raises
    /// no keyboard. Its kind of input set again, its face is given again, as Android draws a password's in its own.
    func setReadOnly(_ readOnly: Bool) {
        guard readOnly != isReadOnly else { return }

        isReadOnly = readOnly
        applyInputType()
        applyTypeface()
    }

    /// Gives the field its kind of input - which also gives it the key listener that kind edits with - and takes
    /// the listener away again where the field is read only; and tells autofill what its words are.
    private func applyInputType() {
        Java.call(reference, JavaAPI.setInputType, .int(inputType))
        let hints = traits.autofillHints
        Java.frame {
            Java.call(reference, JavaAPI.setAutofillHints, .object(hints.isEmpty ? nil : Java.strings(hints)))
        }
        if isReadOnly { Java.call(reference, JavaAPI.setKeyListener, .object(nil)) }
        Java.call(reference, JavaAPI.setShowSoftInputOnFocus, .bool(!isReadOnly))
    }

    /// Selects `length` characters from `position`: a caret where `length` is zero.
    func select(from position: Int, length: Int) {
        let selection = InputWordsArithmetic.utf16Selection(start: position, length: length, in: text)
        ProgramWrite.perform {
            Java.call(
                reference, JavaAPI.setSelection, .int(Int32(selection.start)),
                .int(Int32(selection.start + selection.length)))
        }
        selections.applied(TextSelection(start: position, count: length), in: text)
    }

    override func detach() {
        super.detach()
        onTextChanged = nil
        onSelectionChanged = nil
        onSubmitted = nil
    }
}
