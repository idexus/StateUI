// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A native AppKit choice field with StateUI's strict program/user boundary.
///
/// `NSPopUpButton.title` inserts a real menu item when nothing is selected.
/// The separate pass-through label keeps StateUI's placeholder outside the
/// choice collection, so every native index remains a StateUI item index.
@MainActor
final class AppKitPickerView: NSView, AppKitHidingContents, NSMenuDelegate {
    override func accessibilityChildren() -> [Any]? {
        AppKitHiddenContents.children(of: self) { super.accessibilityChildren() }
    }
    var onSelectionChanged: ((Int) -> Void)?
    var onOpened: (() -> Void)?
    var onClosed: (() -> Void)?
    var picture: ((HostPicture) -> NSImage?)?

    private let button = NSPopUpButton(frame: .zero, pullsDown: false)
    private let placeholder = AppKitPickerPlaceholder()
    private var requestedOpen = false
    private var menuOpen = false
    private var openingScheduled = false
    /// Who opened or closed the list: only the user's are heard.
    private var opening = PickerOpening()
    /// The options and the selection as the tree last wrote them (`PickerOptions`).
    private var written = PickerOptions()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)

        button.translatesAutoresizingMaskIntoConstraints = false
        button.target = self
        button.action = #selector(changed(_:))
        button.menu?.delegate = self
        button.imageHugsTitle = true

        placeholder.translatesAutoresizingMaskIntoConstraints = false
        placeholder.lineBreakMode = .byTruncatingTail
        placeholder.maximumNumberOfLines = 1

        addSubview(button)
        addSubview(placeholder)
        NSLayoutConstraint.activate([
            button.leadingAnchor.constraint(equalTo: leadingAnchor),
            button.trailingAnchor.constraint(equalTo: trailingAnchor),
            button.topAnchor.constraint(equalTo: topAnchor),
            button.bottomAnchor.constraint(equalTo: bottomAnchor),
            placeholder.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 9),
            placeholder.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -25),
            placeholder.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    convenience init() {
        self.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitPickerView is created in code")
    }

    override var intrinsicContentSize: NSSize { button.intrinsicContentSize }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        presentRequestedMenuIfPossible()
    }

    var itemTitles: [String] { button.itemTitles }
    var indexOfSelectedItem: Int { button.indexOfSelectedItem }
    var titleOfSelectedItem: String? { button.titleOfSelectedItem }
    var title: String { placeholder.stringValue }
    var font: NSFont? { button.font }
    var isEnabled: Bool {
        get { button.isEnabled }
        set { button.isEnabled = newValue }
    }

    func apply(
        items: [ShownChoice],
        selectedIndex: Int,
        writeSelection: Bool,
        title: String?,
        font: NSFont,
        textColor: NSColor,
        tint: NSColor?,
        alignment: TextAlignment,
        enabled: Bool,
        open: Bool,
        writeOpen: Bool
    ) {
        let alignment = NSTextAlignment(alignment, in: userInterfaceLayoutDirection)
        ProgramWrite.perform {
            let write = written.write(items, selectedIndex: selectedIndex, selectedIndexChanged: writeSelection)
            if let choices = write.options {
                button.removeAllItems()
                // Into its menu: the button's own way takes away the item that had the same words, and two values may.
                for choice in choices {
                    let item = NSMenuItem(title: choice.words, action: nil, keyEquivalent: "")
                    item.image = choice.glyph(picture, tinted: false)
                    button.menu?.addItem(item)
                }
                button.menu?.delegate = self
            }

            button.font = font
            button.alignment = alignment
            button.isEnabled = enabled
            button.contentTintColor = tint
            styleItems(font: font, color: textColor, alignment: alignment)

            if write.writesSelection {
                if let selected = write.selectedIndex { button.selectItem(at: selected) } else { button.select(nil) }
            }

            placeholder.stringValue = title ?? ""
            placeholder.font = font
            placeholder.textColor = .placeholderTextColor
            placeholder.alignment = alignment
            updatePlaceholder()
        }

        if writeOpen { setOpen(open) }
    }

    private func styleItems(font: NSFont, color: NSColor, alignment: NSTextAlignment) {
        for (index, item) in button.itemArray.enumerated() {
            item.attributedTitle = styled(
                written.options[index].words,
                font: font,
                color: color,
                alignment: alignment)
        }
    }

    private func styled(
        _ text: String,
        font: NSFont,
        color: NSColor,
        alignment: NSTextAlignment
    ) -> NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = alignment
        return NSAttributedString(
            string: text,
            attributes: [
                .font: font,
                .foregroundColor: color,
                .paragraphStyle: paragraph,
            ])
    }

    /// The placeholder while none is selected, and of the one that is its picture, its words or both, as it shows; the list's
    /// rows are read, and say their words beside their pictures whatever the field shows.
    private func updatePlaceholder() {
        let selected = button.indexOfSelectedItem
        placeholder.isHidden = selected >= 0
        guard written.options.indices.contains(selected), button.selectedItem?.image != nil else { return button.imagePosition = .noImage }
        let option = written.options[selected]
        // The field is one line tall: a picture over its words, or under them, would stand out of it.
        let side = option.side().isBeside ? option.side() : .start
        button.imagePosition = option.showsWords ? AppKitRegistrations.imagePosition(side) : .imageOnly
    }

    private func setOpen(_ open: Bool) {
        requestedOpen = open

        if open {
            presentRequestedMenuIfPossible()
        } else if opening.programAsks(open: false, shown: menuOpen) {
            button.menu?.cancelTracking()
        }
    }

    /// What opens a picker's menu in a test, in place of the pop-up button's
    /// click: the native menu's tracking holds the run loop until a user
    /// ends it. Taken when the opening is scheduled, so an opening that runs
    /// late still reaches the test that asked for it.
    static var opensMenuForTesting: ((AppKitPickerView) -> Void)?

    private func presentRequestedMenuIfPossible() {
        guard requestedOpen, window != nil, !menuOpen, !openingScheduled else { return }
        openingScheduled = true
        let opensForTesting = Self.opensMenuForTesting

        Task { @MainActor [weak self] in
            guard let self else { return }
            self.openingScheduled = false
            guard self.requestedOpen, self.window != nil, self.opening.programAsks(open: true, shown: self.menuOpen)
            else { return }
            if let opensForTesting {
                opensForTesting(self)
            } else {
                self.button.performClick(nil)
            }
        }
    }

    @objc private func changed(_ sender: NSPopUpButton) {
        guard !ProgramWrite.isWriting else { return }
        updatePlaceholder()
        onSelectionChanged?(button.indexOfSelectedItem)
    }

    func menuWillOpen(_ menu: NSMenu) {
        menuOpen = true
        if opening.heard(open: true) { onOpened?() }
    }

    func menuDidClose(_ menu: NSMenu) {
        menuOpen = false
        requestedOpen = false
        if opening.heard(open: false) { onClosed?() }
    }

    var contentTintForTesting: NSColor? { button.contentTintColor }

    func chooseForTesting(index: Int) {
        if written.options.indices.contains(index) {
            button.selectItem(at: index)
        } else {
            button.select(nil)
        }
        changed(button)
    }
}

private final class AppKitPickerPlaceholder: NSTextField {
    convenience init() {
        self.init(labelWithString: "")
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

extension AppKitPickerView: AppKitAccessibilityPresenting {
    var presentedControl: NSView { button }
}

#endif
