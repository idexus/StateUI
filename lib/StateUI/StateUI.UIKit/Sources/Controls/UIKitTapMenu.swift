// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit

/// The menu a button's tap opens: UIKit's primary action, or, where the button is dragged, opened as the tap ends -
/// a menu shown as the primary action opens on touch-down, taking the long press the drag lifts on. The button holds
/// a dragged one's menu only while it shows.
/// Design: docs/design/platforms/uikit/controls.md#a-dragged-buttons-menu
@MainActor
struct UIKitTapMenu {
    /// The menu a dragged button's tap opens as it ends; nil where the button is not dragged or offers none.
    private(set) var waiting: UIMenu?

    /// Gives `button` `menu` to open with its tap: as its primary action, or, while `dragged`, as the tap ends.
    mutating func offer(_ menu: UIMenu?, on button: UIButton, dragged: Bool) {
        let showing = waiting != nil && button.menu != nil
        waiting = dragged ? menu : nil
        button.menu = dragged && !showing ? nil : menu
        button.showsMenuAsPrimaryAction = button.menu != nil
    }

    /// Opens the waiting menu as the tap ends; false where the tap is the button's own.
    func tapped(_ button: UIButton) -> Bool {
        guard let waiting else { return false }
        guard button.menu == nil else { return true }
        button.menu = waiting
        button.showsMenuAsPrimaryAction = true
        button.performPrimaryAction()
        return true
    }

    /// Takes the waiting menu back from `button` as it closes, so the next long press is the drag's again.
    func closed(_ button: UIButton, animator: (any UIContextMenuInteractionAnimating)?) {
        guard waiting != nil else { return }
        let take = { [weak button] in
            button?.menu = nil
            button?.showsMenuAsPrimaryAction = false
        }
        if let animator { animator.addCompletion(take) } else { take() }
    }
}
#endif
