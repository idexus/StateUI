// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A native AppKit switch and the words it says beside it: the words at its start, the switch at its end, as macOS
/// stands a switch in its settings. A click on the words flips it, and the switch carries them as its name; the
/// program's writes report nothing.
/// Design: docs/design/platforms/appkit/views.md#a-switchs-words
@MainActor
final class AppKitSwitchView: NSView, AppKitHidingContents, AppKitAccessibilityPresenting {
    override func accessibilityChildren() -> [Any]? {
        AppKitHiddenContents.children(of: self) { super.accessibilityChildren() }
    }
    var onToggled: ((Bool) -> Void)?

    /// The switch itself, which the user and assistive technology act on.
    let control = NSSwitch()

    /// The words beside it; hidden where it says none.
    let caption = NSTextField(labelWithString: "")

    /// The room between the words and the switch.
    private static let gap: CGFloat = 8

    var presentedControl: NSView { control }

    /// The name the author gives the switch for assistive technology; nil leaves it named by its words.
    var authoredLabel: String? {
        didSet { name() }
    }

    /// The content standing in place of its words; nil for a switch made for its words.
    let content: AppKitToggleContent?

    override var isFlipped: Bool { true }

    /// A switch; `holdsContent` makes it for the views it stands in place of its words, a click on them turning it
    /// as a click on its words does.
    init(holdsContent: Bool = false) {
        content = holdsContent ? AppKitToggleContent(form: .switch, gap: Self.gap) : nil
        super.init(frame: .zero)
        control.target = self
        control.action = #selector(changed(_:))
        caption.isHidden = true
        caption.lineBreakMode = .byWordWrapping
        caption.maximumNumberOfLines = 0
        caption.setAccessibilityElement(false)
        caption.addGestureRecognizer(NSClickGestureRecognizer(target: self, action: #selector(captionClicked)))
        addSubview(caption)
        if let content {
            content.layout.addGestureRecognizer(NSClickGestureRecognizer(target: self, action: #selector(captionClicked)))
            addSubview(content.layout)
        }
        addSubview(control)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitSwitchView is created in code")
    }

    /// Whether the switch is on.
    var state: NSControl.StateValue { control.state }

    /// Whether it is on, whether it can be turned, and its words - beside it where `wordsShown`, naming it either way.
    func apply(toggled: Bool, enabled: Bool, text: String, textColor: NSColor?, font: NSFont? = nil, wordsShown: Bool = true) {
        ProgramWrite.perform {
            control.state = toggled ? .on : .off
            control.isEnabled = enabled
        }
        caption.stringValue = text
        caption.textColor = enabled ? textColor ?? .labelColor : .disabledControlTextColor
        caption.font = font ?? NSFont.systemFont(ofSize: NSFont.systemFontSize)
        caption.isHidden = text.isEmpty || !wordsShown || content != nil
        name()
        invalidateIntrinsicContentSize()
        needsLayout = true
    }

    override var intrinsicContentSize: NSSize {
        let toggle = control.intrinsicContentSize
        if let content { return content.size(mark: toggle, width: nil) }
        guard !caption.isHidden else { return toggle }
        let words = wordsSize
        return NSSize(width: words.width + Self.gap + toggle.width, height: max(words.height, toggle.height))
    }

    /// The room the words draw in whole: their cell's own size - a label's intrinsic width leaves out the cell's
    /// insets, and words given only that much end cut short.
    private var wordsSize: NSSize { wordsSize(width: .greatestFiniteMagnitude) }

    /// The same, on as many lines as they take in `width`.
    private func wordsSize(width: CGFloat) -> NSSize {
        let room = NSRect(x: 0, y: 0, width: width, height: .greatestFiniteMagnitude)
        let size = caption.cell?.cellSize(forBounds: room) ?? caption.intrinsicContentSize
        return NSSize(width: size.width.rounded(.up), height: size.height.rounded(.up))
    }

    /// The switch at the end, the words in the rest from the start - the end and the start as the view lays out.
    override func layout() {
        super.layout()
        let toggle = control.intrinsicContentSize
        let rightToLeft = userInterfaceLayoutDirection == .rightToLeft
        if let content {
            control.frame = content.place(in: bounds, mark: toggle, rightToLeft: rightToLeft)
            return
        }
        let room = max(0, bounds.width - toggle.width - Self.gap)
        let words = wordsSize(width: room)
        control.frame = NSRect(
            x: rightToLeft ? 0 : bounds.width - toggle.width, y: (bounds.height - toggle.height) / 2,
            width: toggle.width, height: toggle.height)
        caption.frame = NSRect(
            x: rightToLeft ? bounds.width - room : 0, y: (bounds.height - words.height) / 2,
            width: room, height: words.height)
    }

    /// Stands `item` as its content; nil stands none.
    func setContent(_ item: AppKitLayoutChild?) {
        guard let content else { return }
        content.layout.setItem(item)
        invalidateIntrinsicContentSize()
        needsLayout = true
    }

    /// The switch named for assistive technology by the author's label, else by its words, in sight or not.
    private func name() {
        control.setAccessibilityLabel(authoredLabel ?? (caption.stringValue.isEmpty ? nil : caption.stringValue))
    }

    @objc private func changed(_ sender: NSSwitch) {
        guard !ProgramWrite.isWriting else { return }
        onToggled?(control.state == .on)
    }

    @objc private func captionClicked() {
        turnAsTheUser()
    }

    /// Turns it as the user's click does: the switch flips and reports the turn.
    func turnAsTheUser() {
        guard control.isEnabled else { return }
        control.performClick(nil)
    }

    func toggleForTesting() {
        control.state = control.state == .on ? .off : .on
        changed(control)
    }

    func clickWordsForTesting() {
        captionClicked()
    }
}

extension AppKitSwitchView: AppKitWidthConstrainedMeasuring {
    /// The switch and its words `width` wide: words wider than their room stand on more lines.
    /// Design: docs/design/platforms/appkit/views.md#a-switchs-words
    func fittingContentSize(width: CGFloat?) -> NSSize {
        // The size stated in the tree stands in `fittingSize`; the words' one line in `intrinsicContentSize` alone.
        let natural = fittingSize
        guard let width, width.isFinite, width < intrinsicContentSize.width else { return natural }
        let toggle = control.intrinsicContentSize
        if let content { return content.size(mark: toggle, width: width) }
        guard !caption.isHidden else { return natural }
        let words = wordsSize(width: max(0, width - toggle.width - Self.gap))
        return NSSize(width: width, height: max(words.height, toggle.height))
    }
}

/// A native checkbox and the words it says beside its box, with the same one-report boundary as the switch.
@MainActor
final class AppKitCheckBoxView: NSButton {
    var onToggled: ((Bool) -> Void)?

    /// The content standing in place of its words, after its box; nil for a box made for its words.
    let content: AppKitToggleContent?

    /// A check box; `holdsContent` makes it for the views it stands in place of its words, a click on them its own.
    init(holdsContent: Bool = false) {
        content = holdsContent ? AppKitToggleContent(form: .checkbox, gap: Self.gap) : nil
        super.init(frame: .zero)
        setButtonType(.switch)
        title = ""
        cell?.wraps = true
        cell?.lineBreakMode = .byWordWrapping
        target = self
        action = #selector(changed(_:))
        if let content { addSubview(content.layout) }
    }

    /// The room between the box and its content.
    private static let gap: CGFloat = 4

    /// The box alone, as AppKit sizes it with no words.
    private var box: NSSize {
        let cell = NSButtonCell()
        cell.setButtonType(.switch)
        cell.title = ""
        cell.controlSize = controlSize
        return cell.cellSize
    }

    override var intrinsicContentSize: NSSize {
        content?.size(mark: box, width: nil) ?? super.intrinsicContentSize
    }

    override func layout() {
        super.layout()
        _ = content?.place(in: bounds, mark: box, rightToLeft: userInterfaceLayoutDirection == .rightToLeft)
    }

    /// Stands `item` as its content; nil stands none.
    func setContent(_ item: AppKitLayoutChild?) {
        guard let content else { return }
        content.layout.setItem(item)
        invalidateIntrinsicContentSize()
        needsLayout = true
    }

    /// The hand on its content is the box's own click.
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let hit = super.hitTest(point) else { return nil }
        guard let content, content.holds(hit) else { return hit }
        return self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitCheckBoxView is created in code")
    }

    /// The box, and the words it says beside it - in the color and font the tree gives them, else the platform's: a
    /// tint colors the box alone, where AppKit's content tint would draw the words in it too. Words out of sight
    /// leave the box at its start with no title; they name it still (`MountedElement.accessibilityDescription`).
    func apply(
        checked: Bool, enabled: Bool, tint: NSColor?, text: String, textColor: NSColor?, font: NSFont? = nil,
        wordsShown: Bool = true
    ) {
        let words = wordsShown && content == nil ? text : ""
        ProgramWrite.perform {
            state = checked ? .on : .off
            isEnabled = enabled
            contentTintColor = tint
            self.font = font ?? NSFont.systemFont(ofSize: NSFont.systemFontSize)
            let plain: NSColor? = tint == nil && font == nil ? nil : enabled ? .controlTextColor : .disabledControlTextColor
            if let textColor = textColor ?? plain {
                attributedTitle = NSAttributedString(string: words, attributes: [
                    .font: font ?? NSFont.systemFont(ofSize: NSFont.systemFontSize), .foregroundColor: textColor,
                ])
            } else {
                title = words
            }
        }
    }

    @objc private func changed(_ sender: NSButton) {
        guard !ProgramWrite.isWriting else { return }
        onToggled?(state == .on)
    }

    func toggleForTesting() {
        state = state == .on ? .off : .on
        changed(self)
    }
}

extension AppKitCheckBoxView: AppKitWidthConstrainedMeasuring {
    /// The box and its words `width` wide: words wider than their room stand on more lines.
    func fittingContentSize(width: CGFloat?) -> NSSize {
        let natural = fittingSize
        guard let width, width.isFinite, width < intrinsicContentSize.width else { return natural }
        if let content { return content.size(mark: box, width: width) }
        let lines = cell?.cellSize(forBounds: NSRect(x: 0, y: 0, width: width, height: .greatestFiniteMagnitude)) ?? natural
        return NSSize(width: width, height: max(natural.height, lines.height.rounded(.up)))
    }
}
#endif
