// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit

/// A button on the bar at a page's foot whose click opens its menu - its words, its picture, an arrow where it says so
/// - or a split button's arrow beside the button whose click is its own: an accessory bar control as its neighbors,
/// bare at rest, its menu opened too by assistive technology asking for it.
/// Design: docs/design/platforms/appkit/runtime.md#the-bar-at-the-foot
@MainActor
final class AppKitBarMenuButton: NSButton {
    /// The menu its click opens.
    let offered = NSMenu()

    override func mouseDown(with event: NSEvent) {
        guard isEnabled else { return super.mouseDown(with: event) }
        highlight(true)
        showMenu()
        highlight(false)
    }

    override func accessibilityRole() -> NSAccessibility.Role? {
        .menuButton
    }

    /// A press of the focused button by the keyboard, or by assistive technology, opens the menu as a click does.
    override func performClick(_ sender: Any?) {
        showMenu()
    }

    override func accessibilityPerformPress() -> Bool {
        showMenu()
        return true
    }

    override func accessibilityPerformShowMenu() -> Bool {
        showMenu()
        return true
    }

    /// Opens the menu under the button, at least as wide - none while the button is disabled.
    private func showMenu() {
        guard isEnabled else { return }
        offered.minimumWidth = bounds.width
        offered.popUp(positioning: nil, at: NSPoint(x: 0, y: isFlipped ? bounds.maxY + 2 : bounds.minY - 2), in: self)
    }
}

/// A split button on the bar at a page's foot: the button whose click is its own action, and beside it the arrow
/// opening its menu (`AppKitBarMenuButton`) - two accessory bar controls, each bare at rest.
/// Design: docs/design/platforms/appkit/runtime.md#the-bar-at-the-foot
@MainActor
final class AppKitBarSplit: NSStackView {
    let button: NSButton
    let arrow = AppKitBarMenuButton()

    init(button: NSButton) {
        self.button = button
        super.init(frame: .zero)
        orientation = .horizontal
        spacing = 0
        addArrangedSubview(button)
        addArrangedSubview(arrow)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }
}

#endif
