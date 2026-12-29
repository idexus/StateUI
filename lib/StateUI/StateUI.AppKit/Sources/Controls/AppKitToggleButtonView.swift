// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A native button that stays pressed while it is on - a toggle's form on a toolbar: its words its title, its picture
/// its state's, a click turning it, with the same one-report boundary as the switch and the check box.
/// Design: docs/design/views/controls.md#a-toggles-form
@MainActor
final class AppKitToggleButtonView: NSButton, AppKitPictureResolving {
    /// A button's cell, which stands the face inside the room the tree keeps.
    override class var cellClass: AnyClass? {
        get { AppKitButtonCell.self }
        set {}
    }

    var onToggled: ((Bool) -> Void)?

    var picture: ((HostPicture) -> NSImage?)?

    /// The color of its face while it is on; nil for the platform's.
    private(set) var tint: NSColor?

    /// What it shows of its words and its picture.
    private var face = ToggleFace<NSImage>(said: nil, form: .button, hasText: false)

    /// Its words, and the color they stand in where the tree gives one.
    private var words = (text: "", color: NSColor?.none, font: NSFont?.none)

    /// Its own box, painted as the tree writes it - a button's - and whose face it stands in.
    private let box = AppKitButtonBox()
    private var buttonFace = ButtonFace(background: nil, stroke: nil)

    /// The side of its words its picture stands on.
    private var side = NSControl.ImagePosition.imageLeading

    /// The layout its content stands in, in place of its words and picture; nil for a button made for its words.
    /// Design: docs/design/host/tree.md#a-controls-content
    let contentLayout: AppKitSingleChildView?

    /// A toggle's button; `holdsContent` makes it for the views it stands in place of its words and picture.
    init(holdsContent: Bool = false) {
        contentLayout = holdsContent ? AppKitSingleChildView() : nil
        super.init(frame: .zero)
        if let contentLayout { addSubview(contentLayout) }
        box.button = self
        setButtonType(.pushOnPushOff)
        imageHugsTitle = true
        bezelStyle = .push
        title = ""
        target = self
        action = #selector(changed(_:))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitToggleButtonView is created in code")
    }

    /// Whether it stands pressed, whether it can be turned, its tint - its face while it is on - and its words, in
    /// their color where the tree gives one, and its picture as `face` shows them: its words name it either way.
    func apply(
        on: Bool, enabled: Bool, tint: NSColor?, text: String, textColor: NSColor?, font: NSFont?, face: ToggleFace<NSImage>
    ) {
        self.face = face
        words = (text, textColor, font)
        ProgramWrite.perform {
            state = on ? .on : .off
            isEnabled = enabled
            self.tint = tint
            showFace()
        }
    }

    /// Its box - a fill, an outline and the shape both follow, a button's - and the face it stands in: the tree's
    /// where it paints one, else the bezel; and the side of its words its picture stands on.
    func setBox(fill: NSColor?, outline: (color: NSColor, width: CGFloat)?, shape: BoxShape, face: ButtonFace,
                side: NSControl.ImagePosition) {
        buttonFace = face
        self.side = side
        box.set(fill: fill, outline: outline, shape: shape)
        isBordered = face.isPlatforms
        showFace()
    }

    /// Its face as it stands: its tint while on - on the bezel alone, a painted face keeping what the tree paints -
    /// its words where they show, its picture.
    private func showFace() {
        let on = state == .on
        bezelColor = on && buttonFace.wearsAccentWhileOn ? tint : nil
        let shown = face.shown
        // Holding content it shows that in place of its words and picture, which name it still.
        let title = shown.text && contentLayout == nil ? words.text : ""
        font = words.font ?? NSFont.systemFont(ofSize: NSFont.systemFontSize)
        if words.color != nil || words.font != nil {
            attributedTitle = NSAttributedString(string: title, attributes: [
                .font: words.font ?? NSFont.systemFont(ofSize: NSFont.systemFontSize),
                .foregroundColor: words.color ?? (isEnabled ? NSColor.controlTextColor : .disabledControlTextColor),
            ])
        } else {
            self.title = title
        }
        image = shown.picture
        contentTintColor = words.color
        imageScaling = .scaleProportionallyDown
        imagePosition = image == nil ? .noImage : title.isEmpty ? .imageOnly : side
    }

    override func draw(_ dirtyRect: NSRect) {
        box.drawOval(in: bounds)
        super.draw(dirtyRect)
    }

    override func layout() {
        super.layout()
        box.paint()
        if let contentLayout, let cell = cell as? AppKitButtonCell {
            contentLayout.frame = cell.clear(of: bounds).insetBy(dx: bezel.width, dy: bezel.height)
        }
    }

    /// The room the bezel keeps round the content: a button drawing a box of its own takes no bezel.
    private var bezel: NSSize {
        isBordered ? AppKitButtonView.bezelRoom : .zero
    }

    override var intrinsicContentSize: NSSize {
        guard let contentLayout else {
            let size = super.intrinsicContentSize
            return (cell as? AppKitButtonCell)?.labelSize(size) ?? size
        }
        let padding = (cell as? AppKitButtonCell)?.padding ?? NSEdgeInsetsZero
        let content = contentLayout.fittingContentSize(width: nil)
        return NSSize(
            width: content.width + padding.left + padding.right + 2 * bezel.width,
            height: content.height + padding.top + padding.bottom + 2 * bezel.height)
    }

    /// The hand on its content is the button's.
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let hit = super.hitTest(point) else { return nil }
        guard let contentLayout, hit === contentLayout || hit.isDescendant(of: contentLayout) else { return hit }
        return self
    }

    /// Stands `item` as its content; nil stands none.
    func setContent(_ item: AppKitLayoutChild?) {
        guard let contentLayout else { return }
        contentLayout.setItem(item)
        invalidateIntrinsicContentSize()
        needsLayout = true
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas where area.owner === self { removeTrackingArea(area) }
        addTrackingArea(NSTrackingArea(
            rect: .zero, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self))
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        box.pointerEntered(enabled: isEnabled)
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        box.pointerLeft()
    }

    @objc private func changed(_ sender: NSButton) {
        guard !ProgramWrite.isWriting else { return }
        showFace()
        onToggled?(state == .on)
    }
}

extension AppKitToggleButtonView: AppKitToggling {
    var form: ToggleForm { .button }

    func turnAsTheUser() {
        performClick(nil)
    }
}

#endif
