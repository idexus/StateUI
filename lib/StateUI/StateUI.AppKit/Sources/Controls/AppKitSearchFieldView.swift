// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A SearchField: AppKit's own search field (`AppKitSearchWordsField`), held in a view of the element's own, so
/// AppKit's secure field can stand in its place while its words are hidden (`FieldControl`), and the search field can
/// be lent to a window toolbar's search item.
/// Design: docs/design/platforms/appkit/registrations.md#a-search-field
@MainActor
final class AppKitSearchFieldView: NSView {
    /// The search field, standing in the holder, hidden in it while the words are, or lent to a toolbar.
    let search = AppKitSearchWordsField()

    /// The secure field standing in the search field's place while the words are hidden; nil while they show.
    private(set) var secure: AppKitTextFieldView?

    /// The field standing now.
    var textField: NSTextField { secure?.textField ?? search }

    /// Whether a toolbar's search item holds the search field in the bar rather than the holder.
    private(set) var isLent = false

    /// What the user typed, and their Return, in the field standing; a field that left says nothing.
    var onTextChanged: ((String) -> Void)?
    var onSubmitted: (() -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        search.onTextChanged = { [weak self] typed in
            guard let self, secure == nil else { return }
            onTextChanged?(typed)
        }
        search.onSubmitted = { [weak self] in
            guard let self, secure == nil else { return }
            onSubmitted?()
        }
        stand(search)
    }

    convenience init() {
        self.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitSearchFieldView is created in code")
    }

    /// The case the search holds its words in; nil for as they are typed.
    var textCase: TextCase? {
        get { search.textCase }
        set {
            search.textCase = newValue
            secure?.textCase = newValue
        }
    }

    override var intrinsicContentSize: NSSize { (secure ?? search).intrinsicContentSize }

    /// The direction the element is laid out in, which the search field sets its words and its parts by.
    override var userInterfaceLayoutDirection: NSUserInterfaceLayoutDirection {
        didSet {
            search.userInterfaceLayoutDirection = userInterfaceLayoutDirection
            secure?.userInterfaceLayoutDirection = userInterfaceLayoutDirection
        }
    }

    /// The search field the bar holds, while lent; nil while it stands in the holder.
    var lentField: NSView? { isLent ? search : nil }

    /// Gives the search field to a toolbar's search item, which holds it in the bar from now on: a secure field
    /// standing in its place gives way, the words shown - said - and the holder's being hidden and its opacity
    /// reach the field in the bar.
    func lend() -> AppKitSearchWordsField {
        if let secure {
            let words = secure.textField.stringValue
            self.secure = nil
            secure.removeFromSuperview()
            ProgramWrite.perform { search.stringValue = words }
            sayShownInTheBar()
        }
        isLent = true
        search.isHidden = isHidden
        search.alphaValue = alphaValue
        return search
    }

    override var isHidden: Bool {
        didSet { if isLent { search.isHidden = isHidden } }
    }

    override var alphaValue: CGFloat {
        didSet { if isLent { search.alphaValue = alphaValue } }
    }

    /// Applies what the tree says of the search to the field standing - the secure one while `hidden` - every
    /// value at once, so the search field coming back takes what changed while it was away.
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
        hidden: Bool,
        maximumLength: Int?,
        traits: InputTraits,
        cursorPosition: Int?,
        selectionLength: Int?,
        writeSelection: Bool
    ) {
        hide(hidden)
        if let secure {
            secure.apply(
                text: text, writeText: writeText, placeholder: placeholder, placeholderColor: placeholderColor,
                foregroundColor: foregroundColor, backgroundColor: backgroundColor, font: font,
                horizontalAlignment: horizontalAlignment, enabled: enabled, readOnly: readOnly, secure: true,
                maximumLength: maximumLength, traits: traits, cursorPosition: cursorPosition,
                selectionLength: selectionLength, writeSelection: writeSelection)
        } else {
            search.apply(
                text: text, writeText: writeText, placeholder: placeholder, placeholderColor: placeholderColor,
                foregroundColor: foregroundColor, backgroundColor: backgroundColor, font: font,
                horizontalAlignment: horizontalAlignment, enabled: enabled, readOnly: readOnly,
                maximumLength: maximumLength, traits: traits, cursorPosition: cursorPosition,
                selectionLength: selectionLength, writeSelection: writeSelection)
        }
        invalidateIntrinsicContentSize()
    }

    /// Stands the secure field in the search field's place, or the search field again, carrying the words and the
    /// keyboard over. A search field lent to the bar stays there, its words shown, and says so.
    /// Design: docs/design/platforms/appkit/registrations.md#a-search-field
    private func hide(_ hidden: Bool) {
        let secureStands = FieldControl.standing(for: SearchFieldContract.nodeType, hidden: hidden) == .secure
        guard secureStands != (secure != nil) else { return }
        guard !isLent else {
            if secureStands { sayShownInTheBar() }
            return
        }
        let words = textField.stringValue
        let focused = window.map { AppKitFocus.holds(self, $0.firstResponder) } ?? false
        if secureStands {
            let made = AppKitTextFieldView()
            made.textCase = search.textCase
            made.onTextChanged = { [weak self, weak made] typed in
                guard let self, secure === made else { return }
                onTextChanged?(typed)
            }
            made.onSubmitted = { [weak self, weak made] in
                guard let self, secure === made else { return }
                onSubmitted?()
            }
            secure = made
            // The search field stays, hidden: AppKit draws one put back in a view differently from one never taken.
            if focused { window?.makeFirstResponder(nil) }
            search.isHidden = true
            stand(made)
        } else {
            secure?.removeFromSuperview()
            secure = nil
            search.isHidden = false
        }
        ProgramWrite.perform { textField.stringValue = words }
        if focused { window?.makeFirstResponder(textField) }
        // What its layout measured of the field standing before goes: the parent measures the one standing now.
        invalidateMeasurements()
    }

    private func sayShownInTheBar() {
        Complaints.say("A search field in the window's toolbar shows its words: AppKit's toolbar search item holds a "
            + "search field, which hides none.")
    }

    private func stand(_ field: NSView) {
        field.translatesAutoresizingMaskIntoConstraints = true
        field.autoresizingMask = [.width, .height]
        field.frame = bounds
        field.userInterfaceLayoutDirection = userInterfaceLayoutDirection
        addSubview(field)
    }
}

extension AppKitSearchFieldView: AppKitAccessibilityPresenting {
    var presentedControl: NSView { textField }
}

#endif
