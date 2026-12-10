// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A link: AppKit has no control of its own for one, so a borderless button whose words stand underlined in the
/// system's link color - or the color the tree gives them - under the pointing hand, a link to VoiceOver.
/// Design: docs/design/platforms/appkit/views.md#a-link
@MainActor
final class AppKitLinkView: NSButton {
    /// What a click does: the host layer opens the link's address.
    var onClicked: (() -> Void)?

    /// The layout its content stands in, in place of its words; nil for a link made for its words.
    /// Design: docs/design/host/tree.md#a-controls-content
    let contentLayout: AppKitSingleChildView?

    /// A link; `holdsContent` makes it for the views it stands in place of its words, a click on them its own.
    init(holdsContent: Bool = false) {
        contentLayout = holdsContent ? AppKitSingleChildView() : nil
        super.init(frame: .zero)
        if let contentLayout { addSubview(contentLayout) }
        isBordered = false
        setButtonType(.momentaryChange)
        target = self
        action = #selector(clicked)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitLinkView is created in code")
    }

    /// Its words, in `color` - the system's link color where nil - underlined, and whether it can be chosen.
    func apply(text: String, color: NSColor?, enabled: Bool) {
        // Holding content it shows that in place of its words, which name it still.
        attributedTitle = NSAttributedString(string: contentLayout == nil ? text : "", attributes: [
            .foregroundColor: color ?? .linkColor,
            .underlineStyle: NSUnderlineStyle.single.rawValue,
            .font: NSFont.systemFont(ofSize: NSFont.systemFontSize),
        ])
        setAccessibilityLabel(text)
        isEnabled = enabled
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .pointingHand)
    }

    override func accessibilityRole() -> NSAccessibility.Role? { .link }

    /// Stands `item` as its content; nil stands none.
    func setContent(_ item: AppKitLayoutChild?) {
        guard let contentLayout else { return }
        contentLayout.setItem(item)
        invalidateIntrinsicContentSize()
        needsLayout = true
    }

    override var intrinsicContentSize: NSSize {
        contentLayout?.fittingContentSize(width: nil) ?? super.intrinsicContentSize
    }

    override func layout() {
        super.layout()
        contentLayout?.frame = bounds
    }

    /// The hand on its content is the link's.
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let hit = super.hitTest(point) else { return nil }
        guard let contentLayout, hit === contentLayout || hit.isDescendant(of: contentLayout) else { return hit }
        return self
    }

    @objc private func clicked() {
        onClicked?()
    }
}
#endif
