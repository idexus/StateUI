// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The search on a strip of controls, a page's foot's or a toolbar's in content: its part in the strip's run is the
/// room its field stands in, or the magnifier it folds into (`BarSearchFold`); the field itself stands over the
/// strip, on its part or - opened from the magnifier - across the strip, one view whichever way it stands.
/// Design: docs/design/platforms/appkit/runtime.md#a-search-on-a-strip
@MainActor
final class AppKitBarSearch {
    /// Its part in the strip's run.
    let part = AppKitBarSearchPart()

    /// The search's field.
    let field: AppKitSearchFieldView
    let close = AppKitBarSearchButton()

    var fieldHeight: CGFloat { max(28, field.fittingSize.height) }

    /// Whether it always stands as its magnifier.
    private var collapses = false

    private var fold = BarSearchFold()

    /// How it stands.
    private(set) var standing = BarSearchFold.Standing.field

    /// The search `field` types into, telling `changed` as it may stand otherwise.
    init(_ field: AppKitSearchFieldView, changed: @escaping () -> Void) {
        self.field = field
        field.controlSize = .regular
        field.translatesAutoresizingMaskIntoConstraints = true
        close.controlSize = .regular
        close.isHidden = true
        close.onPressed = { [weak self] in
            guard let self else { return }
            self.field.closeBarSearch()
            fold.letKeyboardGo(holding: self.field.stringValue)
            changed()
        }
        part.button.onPressed = { [weak self] in
            guard let self, self.field.takesInput else { return }
            fold.open()
            changed()
            self.field.superview?.layoutSubtreeIfNeeded()
            self.field.window?.makeFirstResponder(self.field)
        }
        field.onStandingChanged = { [weak self] _ in
            guard let self else { return }
            // Words emptied by the program under no keyboard fold it as letting the keyboard go does.
            if !self.field.isEdited { fold.letKeyboardGo(holding: self.field.stringValue) }
            changed()
        }
    }

    /// Takes whether it always collapses, and the words its magnifier says.
    func take(collapses: Bool, saying words: ChromeWords) {
        self.collapses = collapses
        part.button.say(words.search)
        close.say(words.close, symbol: "xmark.circle.fill")
        close.isEnabled = field.takesInput
        part.button.isEnabled = field.takesInput
    }

    /// Stands it in the `room` the strip's other parts leave.
    func stand(in room: Double) {
        let wasOpened = standing == .opened
        standing = fold.standing(
            room: room, least: AppKitBarSearchPart.least, holdingWords: !field.stringValue.isEmpty,
            isEdited: field.isEdited, collapses: collapses)
        part.isField = standing == .field
        part.button.isHidden = standing != .folded
        field.isHidden = standing == .folded
        if wasOpened != (standing == .opened) {
            close.isHidden = standing != .opened
            field.setShowsClearButton(standing != .opened)
        }
    }

    /// Lets go of its field, which leaves the strip.
    func release() {
        field.onStandingChanged = nil
        close.removeFromSuperview()
        field.setShowsClearButton(true)
        field.removeFromSuperview()
        field.isHidden = false
    }
}

/// A strip's search's part in its run: room for the field, at least `least` wide, or the magnifier.
@MainActor
final class AppKitBarSearchPart: NSView {
    /// The narrowest a bar's search stands as a field: a word and its magnifier.
    static let least = 140.0

    /// What the part is identified by.
    static let identifier = NSUserInterfaceItemIdentifier("StateUI.search")

    /// The magnifier the search folds into.
    let button = AppKitBarSearchButton()

    /// Whether it is the field's room, taking what the strip leaves.
    var isField = false {
        didSet {
            guard isField != oldValue else { return }
            setContentHuggingPriority(isField ? .init(1) : .required, for: .horizontal)
            invalidateIntrinsicContentSize()
        }
    }

    init() {
        super.init(frame: .zero)
        identifier = Self.identifier
        addSubview(button)
        setContentHuggingPriority(.required, for: .horizontal)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override var intrinsicContentSize: NSSize {
        let size = button.fittingSize
        return isField ? NSSize(width: Self.least, height: size.height) : size
    }

    override func layout() {
        super.layout()
        button.frame = bounds
    }
}

/// The magnifier a bar's search folds into: an accessory bar control as the strip's others, bare at rest.
@MainActor
final class AppKitBarSearchButton: NSButton {
    var onPressed: (() -> Void)?

    init() {
        super.init(frame: .zero)
        (title, target, action) = ("", self, #selector(pressed))
        imagePosition = .imageOnly
        bezelStyle = .accessoryBarAction
        controlSize = .small
        showsBorderOnlyWhileMouseInside = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    /// Says `words`, to the eye that rests on it and to assistive technology.
    func say(_ words: String, symbol: String = "magnifyingglass") {
        guard toolTip != words else { return }
        image = NSImage(systemSymbolName: symbol, accessibilityDescription: words)
        toolTip = words
        setAccessibilityLabel(words)
    }

    @objc private func pressed() { onPressed?() }
}
#endif
