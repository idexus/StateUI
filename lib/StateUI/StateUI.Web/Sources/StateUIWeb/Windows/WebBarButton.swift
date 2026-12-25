// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// One action of the bar: its picture, its words beside it where it shows them, whether it can be chosen - a menu's
/// opening its entries under it.
@MainActor
final class WebBarButton: WebDOMView {
    private let picture = WebImageView()
    private let words = WebDOMView(tag: "span")

    /// The picture the item asks for, and the one the page could not find; nil for none.
    private var icon: HostPicture?
    private var missing: HostPicture?

    /// The item the button stands for, which hears it chosen.
    private(set) weak var item: MountedElement?

    /// The page its bar, or its part of one, stands over, which a menu of its goes with.
    weak var page: MountedElement?

    /// How the button opens the menu its item holds; nil for an item holding none.
    private var menu: WebButtonMenu?

    /// How the button opens its item's menu, its own for good: an item opening it otherwise is another button.
    let opening: MenuOpening

    /// Whether it stands for words nobody chooses (`ToolbarLabel`): no button, words on the bar itself.
    let isLabel: Bool

    /// A press on it is its own, never a row's or a view's around its bar.
    override var isControl: Bool { !isLabel }

    /// The button standing for `item` among `buttons`, taken out of them - one opening its menu another way, or
    /// another kind, let go of - else a new one.
    static func standing(for item: MountedElement, from buttons: inout [ObjectIdentifier: WebBarButton]) -> WebBarButton {
        let opening = ButtonMenu.opening(of: item)
        let isLabel = item.type == .toolbarLabel
        let standing = buttons.removeValue(forKey: ObjectIdentifier(item))
        if let standing, standing.opening == opening, standing.isLabel == isLabel { return standing }
        standing?.release()
        return WebBarButton(opening: opening, isLabel: isLabel)
    }

    /// A button for an item opening a menu as `opening` says, or words where it is a label.
    init(opening: MenuOpening = .none, isLabel: Bool = false) {
        self.opening = opening
        self.isLabel = isLabel
        super.init(tag: isLabel ? "span" : "button")
        WebRelay.insert(picture.node, into: node, at: 0)
        WebRelay.insert(words.node, into: node, at: 1)
        guard !isLabel else {
            attribute("class", "stateui-bar-label")
            return
        }
        attribute("type", "button")
        if opening != .none {
            // A bar's button holds no context menu of its own: asked for a menu, its own opens.
            let open = { [weak self] in
                guard let self, let item else { return }
                WebMenu(ButtonMenu.entries(of: item)).show(under: self, of: page)
            }
            menu = WebButtonMenu(on: self, opening, open: open, asked: open)
        }
        listen("click") { [weak self] in
            guard let self, menu?.takes() != true, let item, let element = item.native as? WebElement else { return }
            guard item.type == .menu else { return element.choose() }
            WebMenu(MenuEntry.entries(of: item)).show(under: self, of: page)
        }
        // The pointer over the button and a press on it, which its item's states follow.
        for (said, event) in [("pointerenter", EventKey.pointerEntered), ("pointerleave", .pointerExited),
                              ("pointerdown", .pressed), ("pointerup", .released), ("pointercancel", .released)] {
            listen(said) { [weak self] in (self?.item?.native as? WebElement)?.hearOnBar(event) }
        }
    }

    func show(_ item: MountedElement) {
        self.item = item
        // Read as a menu's entry is (`MenuEntry`).
        let entry = MenuEntry.entry(of: item)
        icon = entry.icon
        if missing != icon { missing = nil }
        picture.onNotFound = { [weak self] in
            guard let self else { return }
            missing = icon
            showParts()
        }
        picture.apply(picture: entry.icon, aspect: .fit)
        WebRelay.setText(words.node, entry.title)
        showParts()
        showBarLook { item.value($0) }
        // The name automation finds it by: a bar's words have one as its buttons do.
        attribute("data-identifier", entry.identifier)
        guard !isLabel else { return }
        attribute("aria-label", entry.title)
        attribute("title", entry.title)
        attribute("disabled", entry.isEnabled ? nil : "")
        attribute("data-destructive", entry.isDestructive ? "" : nil)
        if opening == .none { attribute("aria-haspopup", item.type == .menu ? "menu" : nil) }
        // A button whose click opens its menu says so by its arrow, unless the tree says it shows none.
        attribute("data-bare", opening == .click && !ButtonMenu.showsArrow(item) ? "" : nil)
        // A setting is a two-state button: pressed while on.
        attribute("aria-pressed", item.type == .toolbarToggle ? (entry.isOn == true ? "true" : "false") : nil)
        attribute("aria-keyshortcuts", entry.keyboardShortcut.map { WebShortcuts.spelled($0, onApple: WebRelay.onApple) })
    }

    /// The picture where the item asks for one and the page has it, and the words where it asks for them or shows no
    /// picture: a button stands blank for none.
    private func showParts() {
        guard let item else { return }
        let draws = item.showsActionPicture && icon != nil && icon != missing
        picture.setShown(draws)
        words.setShown(isLabel || item.showsActionWords || !draws)
    }

    override func release() {
        menu?.release()
        picture.release()
        words.release()
        super.release()
    }
}
