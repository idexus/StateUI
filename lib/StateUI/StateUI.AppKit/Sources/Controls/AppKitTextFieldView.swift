// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A native single-line text field that can change between ordinary and
/// secure AppKit editors without changing the StateUI element's identity.
@MainActor
final class AppKitTextFieldView: NSView, NSTextFieldDelegate {
    private(set) var textField: NSTextField
    private(set) var isSecure = false
    private(set) var maximumLength: Int?

    /// The case the view holds its words in; nil for as they are typed.
    var textCase: TextCase?

    var onTextChanged: ((String) -> Void)?
    var onSubmitted: (() -> Void)?
    var onSelectionChanged: ((TextSelection) -> Void)?
    var selectionReports = SelectionReports()
    var editedText: NSText? { textField.currentEditor() }

    /// What the field's keyboard and its checking of the words do.
    private var traits = InputTraits(spellChecked: true, predicted: true, purpose: nil)
    private var cursorPosition: Int?
    private var selectionLength: Int?

    override init(frame frameRect: NSRect) {
        let field = AppKitWordsField()
        textField = field
        super.init(frame: frameRect)
        field.selectionMoved = { [weak self] in self?.selectionMoved() }
        install(textField)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitTextFieldView is created in code")
    }

    /// The color the field stands on, in a rounded field's shape; nil for AppKit's own bezel.
    private(set) var fill: NSColor?

    /// The outline and the shape the tree gives the field.
    let outline = AppKitFieldOutline()

    /// Whether the field stands in a box of its own - filled, outlined or shaped - its bezel stepping aside.
    private var boxed: Bool { fill != nil || outline.isDrawn }

    /// How far a field standing in a box of its own sets its words in from its edge, as the rounded bezel does.
    static let inset = NSSize(width: 6, height: 4)

    override var intrinsicContentSize: NSSize {
        var own = textField.intrinsicContentSize
        own.width = textField.leastWidth(own: own.width)
        guard boxed else { return own }
        return NSSize(width: own.width + Self.inset.width * 2, height: own.height + Self.inset.height * 2)
    }

    override func layout() {
        super.layout()
        outline.draw(on: layer, size: bounds.size, ownRadius: boxed ? AppKitTextEditorView.cornerRadius : 0)
        guard boxed else {
            textField.frame = bounds
            (textField as? AppKitBoxedField)?.ringBox = nil
            return
        }
        let height = textField.intrinsicContentSize.height
        textField.frame = NSRect(
            x: Self.inset.width, y: ((bounds.height - height) / 2).rounded(),
            width: max(0, bounds.width - Self.inset.width * 2), height: height)
        (textField as? AppKitBoxedField)?.ringBox = convert(bounds, to: textField)
    }

    /// Outlines and shapes the field as the tree says, its bezel stepping aside while it is.
    /// Design: docs/design/platforms/appkit/registrations.md#a-fields-outline
    func setOutline(stroke: MemberValue?, lineWidth: Double?, shape: MemberValue?) {
        outline.set(stroke: stroke, lineWidth: lineWidth, shape: shape)
        textField.isBordered = false
        textField.isBezeled = !boxed
        wantsLayer = true
        invalidateIntrinsicContentSize()
        needsLayout = true
    }

    /// Applies the StateUI properties that have direct AppKit semantics.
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
        secure: Bool,
        maximumLength: Int?,
        traits: InputTraits,
        cursorPosition: Int?,
        selectionLength: Int?,
        writeSelection: Bool
    ) {
        if secure != isSecure {
            replaceTextField(secure: secure)
        }

        self.maximumLength = maximumLength.map { max(0, $0) }
        self.traits = traits
        (textField as? AppKitWordsField)?.traits = traits
        self.cursorPosition = cursorPosition
        self.selectionLength = selectionLength

        textField.placeholderString = nil
        textField.placeholderAttributedString = nil

        if let placeholderColor, let placeholder {
            textField.placeholderAttributedString = .placeholder(
                placeholder, color: placeholderColor,
                alignment: NSTextAlignment(horizontalAlignment, in: userInterfaceLayoutDirection))
        } else {
            textField.placeholderString = placeholder
        }

        textField.textColor = foregroundColor
        textField.font = font
        textField.isEnabled = enabled
        textField.isEditable = !readOnly
        textField.isSelectable = true
        textField.isAutomaticTextCompletionEnabled = traits.predicts
        textField.contentType = traits.contentType
        textField.alignment = NSTextAlignment(horizontalAlignment, in: userInterfaceLayoutDirection)

        // AppKit's rounded bezel draws its own ground over any color: a field given one stands in the bezel's
        // shape, filled with it. A border and a bezel exclude each other: the border is said first, so the bezel
        // said after it stands. Design: docs/design/platforms/appkit/registrations.md#a-background
        let colored = backgroundColor.map { $0.alphaComponent > 0 } ?? false
        fill = colored ? backgroundColor : nil
        textField.isBordered = false
        textField.isBezeled = !boxed
        textField.bezelStyle = .roundedBezel
        textField.drawsBackground = false
        wantsLayer = true
        layer?.backgroundColor = fill?.cgColor
        needsLayout = true

        if writeText, let text {
            setText(text)
        }

        applyEditorPreferences()
        if writeSelection { applySelection() }
        invalidateMeasurements()
    }

    /// Writes text from StateUI without turning that write into a user report.
    func setText(_ text: String) {
        guard textField.stringValue != text else { return }

        ProgramWrite.perform {
            textField.stringValue = text

            if let editor = textField.currentEditor() {
                editor.string = text
            }

        }
        selectionReports.wordsWritten(text)
        invalidateMeasurements()
    }

    func controlTextDidBeginEditing(_ notification: Notification) {
        applyEditorPreferences()
    }

    func controlTextDidChange(_ notification: Notification) {
        guard !ProgramWrite.isWriting else { return }

        let typed = InputWordsArithmetic.held(
            textField.stringValue, in: textCase, toBound: maximumLength,
            composing: (textField.currentEditor() as? NSTextView)?.hasMarkedText() == true) ?? textField.stringValue

        if typed != textField.stringValue {
            ProgramWrite.perform {
                textField.stringValue = typed

                if let editor = textField.currentEditor() {
                    editor.string = typed
                    editor.selectedRange = NSRange(location: typed.utf16.count, length: 0)
                }

            }
        }

        onTextChanged?(typed)
        selectionAfter(typed)
    }

    @objc func submitted(_ sender: NSTextField) {
        onSubmitted?()
    }

    private func install(_ field: NSTextField) {
        field.delegate = self
        field.target = self
        field.action = #selector(submitted(_:))
        field.maximumNumberOfLines = 1
        field.translatesAutoresizingMaskIntoConstraints = true
        field.autoresizingMask = [.width, .height]
        addSubview(field)
    }

    private func replaceTextField(secure: Bool) {
        let previous = textField
        let words = previous.stringValue
        let wasFirstResponder = window?.firstResponder === previous.currentEditor()
            || window?.firstResponder === previous
        let replacement: NSTextField = secure ? AppKitSecureWordsField() : AppKitWordsField()

        previous.removeFromSuperview()
        textField = replacement
        isSecure = secure
        install(replacement)
        replacement.frame = bounds
        replacement.stringValue = words

        if wasFirstResponder {
            window?.makeFirstResponder(replacement)
        }
    }

    private func applyEditorPreferences() {
        guard let editor = textField.currentEditor() as? NSTextView else { return }

        editor.take(traits)
    }

    /// Only a change of the authored selection moves the caret. A text write,
    /// including the one that carries the user's own typing back, leaves
    /// the caret where the user put it.
    private func applySelection() {
        guard cursorPosition != nil || selectionLength != nil else { return }
        write(TextSelection(start: cursorPosition ?? 0, count: selectionLength ?? 0))
    }

    func typeForTesting(_ text: String) {
        textField.stringValue = text
        controlTextDidChange(Notification(name: NSControl.textDidChangeNotification))
    }
}

extension AppKitTextFieldView: AppKitSelectionTelling {}

extension AppKitTextFieldView: AppKitAccessibilityPresenting {
    var presentedControl: NSView { textField }
}

#endif
