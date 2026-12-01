// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One entry in a menu, which acts when chosen; a setting's entry,
/// standing checked or not, is a `MenuToggle`.
///
///     MenuItem("Save")
///         .icon("nav_media.png")
///         .onClicked { save() }
public struct MenuItem: Element, ItemElement, ActionElement {
    /// The node this entry describes.
    public var node: Node

    /// An entry captioned `text`. Give it an `.onClicked`: an entry that does
    /// nothing is one that looks broken.
    public init(_ text: String) {
        node = Node(contract: MenuItemContract.self)
        node.write(TextElementContract.text, text)
    }

    /// Who this entry is among the menu's others, so it stays matched to itself
    /// when the entries around it come and go; without one it is matched by
    /// position. On the menu bar an entry with the id of an entry in the menu
    /// declared around it stands in that entry's place.
    public func id(_ value: some Hashable) -> Modified {
        modified { $0.identify(value) }
    }
}

extension MenuItem {
    /// The entry standing for a button elsewhere: its caption and what its click does; nil for any other view.
    init?(mirroring button: Node) {
        guard button.type == ButtonContract.nodeType, let title = button.properties[TextElementContract.text.token]?.string
        else { return nil }
        self.init(title)
        node.addHandlers(ClickElementContract.clicked.token, button.events[ClickElementContract.clicked.token] ?? [])
        // Enabled as the button is, given at once or by a state: the item offers no act the button refuses.
        let enabled = EnabledElementContract.isEnabled.token
        node.properties[enabled] = button.properties[enabled]
        node.driven[enabled] = button.driven[enabled]
    }
}
