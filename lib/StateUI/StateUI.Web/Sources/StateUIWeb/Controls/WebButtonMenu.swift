// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// How a button on the page - a button among views, a bar's - opens its menu: its click; as a split button, its click
/// its own, its arrow - a part set off by a line - opening the menu; or held. A split button and a held one hear a
/// right click or a finger held themselves and hand it on, to their context menu where it takes it. The button asks
/// it of each click whether the click was the menu's.
/// Design: docs/design/platforms/web/controls.md#a-buttons-menu
@MainActor
final class WebButtonMenu {
    /// How the button opens its menu, its own for good.
    let opening: MenuOpening

    /// A split button's arrow, the part opening its menu; nil for any other button.
    private var arrow: WebDOMView?

    /// Whether the click under way landed on the arrow, which opened the menu in place of clicking the button.
    private var arrowClicked = false

    /// What opens the menu where a click opens it; nil where the click is the button's own.
    private var opensMenu: (() -> Void)?

    /// Whether a button opening its menu as `opening` says hears the user's asking for a menu itself.
    static func hearsAskingForMenu(_ opening: MenuOpening) -> Bool {
        opening == .arrow || opening == .longPress
    }

    /// Makes `button` open its menu - by `open` - as `opening` says; `asked` answers the user's asking for a menu
    /// where the button hears it.
    init(
        on button: WebDOMView, _ opening: MenuOpening, open: @escaping () -> Void,
        asked: @escaping () -> Void
    ) {
        self.opening = opening
        button.attribute("data-menu", opening == .click ? "opens" : opening == .arrow ? "splits" : "held")
        // A split's arrow is a button of its own beside it, opening the menu as any button is pressed - the keyboard's
        // Enter and Space too.
        if opening == .arrow, let own = (button as? WebButtonView)?.arrow {
            own.listen("click") { open() }
            button.listenForMenu { asked() }
            return
        }
        button.attribute("aria-haspopup", "menu")
        if opening == .click {
            opensMenu = open
            return
        }
        guard opening == .arrow else {
            button.listenForMenu { asked() }
            return
        }

        let arrow = WebDOMView(tag: "span")
        arrow.attribute("class", "stateui-split-arrow")
        arrow.attribute("aria-hidden", "true")
        // Last, after the words and a picture put before them.
        WebRelay.insert(arrow.node, into: button.node, at: .max)
        // A disabled button's arrow opens nothing, though the browser still tells its part the click.
        arrow.listen("click") { [weak self, weak button] in
            guard (button as? WebBarButton)?.item?.isEffectivelyEnabled ?? (button as? WebButtonView)?.isEnabled ?? true else { return }
            self?.arrowClicked = true
            open()
        }
        self.arrow = arrow
        button.listenForMenu { asked() }
    }

    /// Takes a click on the button: true where it was the menu's - its arrow's, or a click opening the menu.
    func takes() -> Bool {
        if arrowClicked {
            arrowClicked = false
            return true
        }
        guard let opensMenu else { return false }
        opensMenu()
        return true
    }

    func release() {
        opensMenu = nil
        arrow?.release()
        arrow = nil
    }
}
