// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A SearchField: AppKit's own search field (`AppKitSearchWordsField`), held in a view of the element's own, so the
/// search field can be lent to a window toolbar's search item.
/// Design: docs/design/platforms/appkit/registrations.md#a-search-field
@MainActor
final class AppKitSearchFieldView: NSView {
    /// The search field, standing in the holder or lent to a toolbar's search item.
    let search = AppKitSearchWordsField()

    /// The field standing now.
    var textField: NSTextField { search }

    /// Whether a toolbar's search item holds the search field in the bar rather than the holder.
    private(set) var isLent = false

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        search.translatesAutoresizingMaskIntoConstraints = true
        search.autoresizingMask = [.width, .height]
        search.frame = bounds
        addSubview(search)
    }

    convenience init() {
        self.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitSearchFieldView is created in code")
    }

    var onTextChanged: ((String) -> Void)? {
        get { search.onTextChanged }
        set { search.onTextChanged = newValue }
    }

    var onSubmitted: (() -> Void)? {
        get { search.onSubmitted }
        set { search.onSubmitted = newValue }
    }

    /// The case the search holds its words in; nil for as they are typed.
    var textCase: TextCase? {
        get { search.textCase }
        set { search.textCase = newValue }
    }

    override var intrinsicContentSize: NSSize { search.intrinsicContentSize }

    /// The direction the element is laid out in, which the search field sets its words and its parts by.
    override var userInterfaceLayoutDirection: NSUserInterfaceLayoutDirection {
        didSet { search.userInterfaceLayoutDirection = userInterfaceLayoutDirection }
    }

    /// Gives the search field to a toolbar's search item, which holds it in the bar from now on.
    func lend() -> AppKitSearchWordsField {
        isLent = true
        return search
    }

    /// Applies what the tree says of the search to the search field.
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
        cursorPosition: Int?,
        selectionLength: Int?,
        writeSelection: Bool
    ) {
        search.apply(
            text: text, writeText: writeText, placeholder: placeholder, placeholderColor: placeholderColor,
            foregroundColor: foregroundColor, backgroundColor: backgroundColor, font: font,
            horizontalAlignment: horizontalAlignment, enabled: enabled, readOnly: readOnly,
            maximumLength: maximumLength, traits: traits, cursorPosition: cursorPosition,
            selectionLength: selectionLength, writeSelection: writeSelection)
        invalidateIntrinsicContentSize()
    }
}

extension AppKitSearchFieldView: AppKitAccessibilityPresenting {
    var presentedControl: NSView { textField }
}

#endif
