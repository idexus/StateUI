// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a button and a toolbar button share: a menu beside its action, and the
/// arrow saying a click opens it. A button whose click only opens a menu is a
/// `Menu`.
///
///     Button("New") { newNote() }
///         .menu { Button("New folder") { newFolder() } }
public protocol ButtonMenuElement: PropertyContainer {}

extension ButtonMenuElement {
    /// Whether a button whose click opens its menu shows the arrow saying so -
    /// true unless said; a button standing for its picture alone may leave it
    /// out. A split button's arrow is its menu's, and a held menu shows none. It
    /// takes no state: the platform makes the button anew to show or hide it.
    public func showsMenuArrow(_ value: Bool) -> Modified {
        setValue(ButtonMenuElementContract.showsMenuArrow, value)
    }
}

extension ButtonMenuElement where Self: Element, Modified == Self {
    /// A menu beside the button's action, holding what a menu holds - `Button`, `Toggle`, `Menu`, `Separator`: the
    /// button splits, its click its own and an arrow of its own opening the menu. A button whose click only opens a
    /// menu is a `Menu`. A held press opens the button's `.contextMenu`. In a menu the button becomes a
    /// submenu with its primary action first, then its `.menu` entries, then its `.contextMenu` entries.
    ///
    ///     Button("Save") { save() }
    ///         .menu { Button("Save as…") { saveAs() } }
    public func menu(@MenuBuilder _ entries: () -> MenuEntries) -> Modified {
        modified {
            // The button's one menu, at its place among its slots; written again, it stands in for the last.
            // Design: docs/design/views/modifiers.md#slot-children
            $0.stand(slot: Node(contract: ButtonMenuContract.self, children: entries().nodes))
            // Its opening with it: a split, said by none.
            $0.properties[ButtonMenuElementContract.menuOpening.token] = nil
        }
    }
}
