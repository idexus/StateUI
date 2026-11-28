// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a button and a toolbar button share: a menu, opened as its opening
/// says, and the arrow saying a click opens it.
///
///     Button("Share").menu {
///         MenuItem("Mail").onClicked { mail() }
///     }
///
///     ToolbarButton("New")
///         .onClicked { newNote() }
///         .menu { MenuItem("New folder").onClicked { newFolder() } }
public protocol ButtonMenuElement: PropertyContainer {}

extension ButtonMenuElement {
    /// Whether a button whose click opens its menu shows the arrow saying so -
    /// true unless said; a button standing for its picture alone may leave it
    /// out. A split button's arrow is its menu's, and a long-pressed one has none. It
    /// takes no state: the platform makes the button anew to show or hide it.
    public func showsMenuArrow(_ value: Bool) -> Modified {
        setValue(ButtonMenuElementContract.showsMenuArrow, value)
    }
}

extension ButtonMenuElement where Self: Element, Modified == Self {
    /// A menu the button opens, holding what a menu holds - `MenuItem`,
    /// `MenuToggle`, `Menu`, `MenuSeparator` - as `opening` says. With no
    /// `.onClicked` a click opens it, an arrow pointing down saying so; with
    /// one the button splits: its click is its own action, and its menu opens
    /// from an arrow of its own. `.longPress` keeps the click the button's own
    /// and opens the menu on a long press, with no arrow.
    ///
    ///     Button("Share").menu {
    ///         MenuItem("Mail").onClicked { mail() }
    ///         MenuItem("Message").onClicked { message() }
    ///     }
    ///
    ///     Button("Save")
    ///         .onClicked { save() }
    ///         .menu { MenuItem("Save as…").onClicked { saveAs() } }
    public func menu(_ opening: ButtonMenuOpening = .automatic, @MenuBuilder _ entries: () -> MenuEntries) -> Modified {
        let menu = modified {
            // The button's one menu, after its own children; written again, it stands in for the last.
            // Design: docs/design/views/modifiers.md#slot-children
            $0.children.removeAll { $0.type == .buttonMenu }
            $0.children.append(Node(contract: ButtonMenuContract.self, children: entries().nodes))
            // Its opening with it: a menu saying none takes no opening an earlier one said.
            $0.properties[ButtonMenuElementContract.menuOpening.token] = nil
        }
        return opening == .automatic ? menu : menu.setValue(ButtonMenuElementContract.menuOpening, opening)
    }
}
