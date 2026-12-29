// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// AppKit's native search field with separate edit and submit reports.
@MainActor
final class AppKitSearchFieldView: NSSearchField, NSSearchFieldDelegate, AppKitSelectionTelling, BarHeldSearch {
    weak var holder: (any SearchHolding)? {
        didSet {
            if (oldValue is AppKitBottomToolbar) != (holder is AppKitBottomToolbar) { showGround(nil) }
        }
    }
    var onTextChanged: ((String) -> Void)?
    var onSelectionChanged: ((TextSelection) -> Void)?
    var selectionReports = SelectionReports()
    var editedText: NSText? { currentEditor() }

    /// The search is its editor's delegate: it hears the selection move.
    @objc(textViewDidChangeSelection:)
    func textViewDidChangeSelection(_ notification: Notification) {
        selectionMoved()
    }
    var onSubmitted: (() -> Void)?

    /// Told as the bar it stands on may stand it otherwise: it lets the keyboard go - true - or the program writes its
    /// words.
    var onStandingChanged: ((_ letsKeyboardGo: Bool) -> Void)?
    private(set) var maximumLength: Int?

    /// Whether its element says it takes input - what a toolbar adopting the field puts back.
    private(set) var takesInput = true

    /// The case the view holds its words in; nil for as they are typed.
    var textCase: TextCase?

    /// What the search's keyboard and its checking of the words do.
    private(set) var traits = InputTraits(spellChecked: true, predicted: true, purpose: nil)
    private var selection: TextSelection?

    /// The words the field last told or was given: the field's action with other words in it is its cancel button's.
    private var told = ""

    /// The color the field stands on, in the search field's capsule; nil for AppKit's own bezel.
    private(set) var fill: NSColor?

    override class var cellClass: AnyClass? {
        get { AppKitSearchFieldCell.self }
        set {}
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        delegate = self
        target = self
        action = #selector(submitted(_:))
        sendsWholeSearchString = true
    }

    convenience init() {
        self.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitSearchFieldView is created in code")
    }

    func apply(
        text: String?,
        writeText: Bool,
        placeholder: String?,
        placeholderColor: NSColor?,
        foregroundColor: NSColor,
        backgroundColor: NSColor?,
        font: NSFont,
        horizontalAlignment: TextAlignment?,
        enabled: Bool,
        readOnly: Bool,
        maximumLength: Int?,
        traits: InputTraits,
        selection: TextSelection?,
        writeSelection: Bool
    ) {
        self.maximumLength = maximumLength.map { max(0, $0) }
        self.traits = traits
        self.selection = selection

        placeholderString = nil
        placeholderAttributedString = nil
        if let placeholderColor, let placeholder {
            placeholderAttributedString = .placeholder(
                placeholder, color: placeholderColor,
                alignment: NSTextAlignment(horizontalAlignment, in: userInterfaceLayoutDirection))
        } else {
            placeholderString = placeholder
        }

        textColor = foregroundColor
        self.font = font
        takesInput = enabled
        isEnabled = enabled
        isEditable = !readOnly
        isSelectable = true
        isAutomaticTextCompletionEnabled = traits.predicts
        contentType = traits.contentType
        alignment = NSTextAlignment(horizontalAlignment, in: userInterfaceLayoutDirection)

        showGround(backgroundColor)
        if writeText, let text { setText(text) }

        applyEditorPreferences()
        if writeSelection { applySelection() }
    }

    // The strip shows through the field's translucent capsule.
    // Design: docs/design/platforms/appkit/registrations.md#a-background
    private func showGround(_ backgroundColor: NSColor?) {
        let color = holder is AppKitBottomToolbar ? NSColor.quaternaryLabelColor : backgroundColor
        let colored = color.map { $0.alphaComponent > 0 } ?? false
        fill = colored ? color : nil
        (cell as? AppKitSearchFieldCell)?.isBoxed = colored
        isBordered = false
        isBezeled = !colored
        drawsBackground = false
        wantsLayer = true
        layer?.backgroundColor = fill?.cgColor
        layer?.cornerRadius = colored ? bounds.height / 2 : 0
        noteFocusRingMaskChanged()
        invalidateIntrinsicContentSize()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        if let fill { layer?.backgroundColor = fill.cgColor }
    }

    func closeBarSearch() {
        if !stringValue.isEmpty {
            setText("")
            onTextChanged?("")
        }
        if isEdited { window?.makeFirstResponder(nil) }
    }

    override var intrinsicContentSize: NSSize {
        var own = super.intrinsicContentSize
        own.width = leastWidth(own: own.width)
        if fill != nil { own.height += AppKitSearchFieldCell.inset.height * 2 }
        return own
    }

    override func layout() {
        super.layout()
        if fill != nil { layer?.cornerRadius = bounds.height / 2 }
    }

    override func drawFocusRingMask() {
        guard fill != nil else { return super.drawFocusRingMask() }
        NSBezierPath(roundedRect: bounds, xRadius: bounds.height / 2, yRadius: bounds.height / 2).fill()
    }

    override var focusRingMaskBounds: NSRect { fill != nil ? bounds : super.focusRingMaskBounds }

    /// Shows AppKit's button that empties the search, or takes it away.
    func setShowsClearButton(_ shows: Bool) {
        guard let cell = cell as? NSSearchFieldCell else { return }
        if !shows { cell.cancelButtonCell = nil } else if cell.cancelButtonCell == nil { cell.resetCancelButtonCell() }
        needsDisplay = true
    }

    func setText(_ text: String) {
        told = text
        guard stringValue != text else { return }
        ProgramWrite.perform {
            stringValue = text
            currentEditor()?.string = text
        }
        selectionReports.wordsWritten(text)
        onStandingChanged?(false)
    }

    /// Whether the user is typing into it: it has the keyboard, and is not letting it go now, while its editor stands still.
    var isEdited: Bool { !letsKeyboardGo && currentEditor() != nil }
    private var letsKeyboardGo = false

    func controlTextDidEndEditing(_ notification: Notification) {
        letsKeyboardGo = true
        defer { letsKeyboardGo = false }
        onStandingChanged?(true)
    }

    func controlTextDidBeginEditing(_ notification: Notification) {
        applyEditorPreferences()
    }

    func controlTextDidChange(_ notification: Notification) {
        guard !ProgramWrite.isWriting else { return }
        let typed = InputWordsArithmetic.held(
            stringValue, in: textCase, toBound: maximumLength,
            composing: (currentEditor() as? NSTextView)?.hasMarkedText() == true) ?? stringValue

        if typed != stringValue {
            ProgramWrite.perform {
                stringValue = typed
                if let editor = currentEditor() {
                    editor.string = typed
                    editor.selectedRange = NSRange(location: typed.utf16.count, length: 0)
                }
            }
        }

        told = typed
        onTextChanged?(typed)
        selectionAfter(typed)
    }

    /// Whether the editor's change is being heard: the action AppKit sends inside it, as the last letter goes, is the
    /// user's typing.
    private var hearsTyping = false

    override func textDidChange(_ notification: Notification) {
        hearsTyping = true
        defer { hearsTyping = false }
        super.textDidChange(notification)
    }

    /// Return submits the search; AppKit's cancel button and Escape empty the field and send the same action - heard
    /// as the words emptied, and on a bar as the search closed.
    @objc private func submitted(_ sender: NSSearchField) {
        guard stringValue == told else {
            told = stringValue
            onTextChanged?(stringValue)
            if holder != nil, stringValue.isEmpty, !hearsTyping { closeBarSearch() }
            return
        }
        onSubmitted?()
    }

    private func applyEditorPreferences() {
        guard let editor = currentEditor() as? NSTextView else { return }
        editor.take(traits)
    }

    /// The search is its editor's delegate: the text checking the user's typing runs follows its traits.
    @objc(textView:willCheckTextInRange:options:types:)
    func textView(
        _ view: NSTextView, willCheckTextIn range: NSRange, options: [NSSpellChecker.OptionKey: Any],
        types: UnsafeMutablePointer<NSTextCheckingTypes>
    ) -> [NSSpellChecker.OptionKey: Any] {
        traits.checking(options)
    }

    /// Only a change of the authored selection moves the caret. A text write,
    /// including the one that carries the user's own typing back, leaves
    /// the caret where the user put it.
    private func applySelection() {
        if let selection { write(selection) }
    }

    var placeholderStringForTesting: String? {
        placeholderAttributedString?.string ?? placeholderString
    }

    func typeForTesting(_ text: String) {
        stringValue = text
        controlTextDidChange(Notification(name: NSControl.textDidChangeNotification))
    }

    func submitForTesting() {
        submitted(self)
    }
}

/// A search field's cell that, standing in a filled capsule with no bezel, sets its magnifier, its words and its
/// cancel button where the bezel sets them along the field, across the middle of its height - drawn and edited.
@MainActor
final class AppKitSearchFieldCell: NSSearchFieldCell {
    /// Whether the field stands in a filled capsule rather than AppKit's bezel.
    var isBoxed = false

    /// How far the capsule sets the field's parts in from its top and bottom edges.
    static let inset = NSSize(width: 0, height: 4)

    override func searchButtonRect(forBounds rect: NSRect) -> NSRect {
        centered(super.searchButtonRect(forBounds: rect), in: rect)
    }

    override func cancelButtonRect(forBounds rect: NSRect) -> NSRect {
        centered(super.cancelButtonRect(forBounds: rect), in: rect)
    }

    override func searchTextRect(forBounds rect: NSRect) -> NSRect {
        words(super.searchTextRect(forBounds: rect), in: rect)
    }

    override func drawingRect(forBounds rect: NSRect) -> NSRect {
        words(super.drawingRect(forBounds: rect), in: rect)
    }

    // AppKit lays the editor of a field with no bezel over its whole frame: a boxed field hands it the words' room.
    override func select(
        withFrame rect: NSRect, in controlView: NSView, editor: NSText, delegate: Any?, start: Int, length: Int
    ) {
        super.select(
            withFrame: isBoxed ? searchTextRect(forBounds: rect) : rect, in: controlView, editor: editor,
            delegate: delegate, start: start, length: length)
    }

    override func edit(withFrame rect: NSRect, in controlView: NSView, editor: NSText, delegate: Any?, event: NSEvent?) {
        super.edit(
            withFrame: isBoxed ? searchTextRect(forBounds: rect) : rect, in: controlView, editor: editor,
            delegate: delegate, event: event)
    }

    /// `part` moved across the middle of `rect`'s height, where the field stands boxed.
    private func centered(_ part: NSRect, in rect: NSRect) -> NSRect {
        guard isBoxed else { return part }
        var moved = part
        moved.origin.y = rect.minY + ((rect.height - part.height) / 2).rounded()
        return moved
    }

    /// The words' room `along` the field, one line high across the middle of `rect`, where the field stands boxed.
    private func words(_ along: NSRect, in rect: NSRect) -> NSRect {
        guard isBoxed else { return along }
        let line = (font ?? .systemFont(ofSize: NSFont.systemFontSize)).boundingRectForFont.height.rounded(.up)
        return NSRect(x: along.minX, y: rect.minY + ((rect.height - line) / 2).rounded(), width: along.width, height: line)
    }
}

#endif
