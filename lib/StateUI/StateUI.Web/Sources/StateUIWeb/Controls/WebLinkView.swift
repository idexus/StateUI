// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A link: the page's own `<a href>`, its words in their color - the browser's link color where the tree gives none
/// - its address there only where the page may open one (`WebFileToolkit.launches`), and a click the host layer
/// opens it on as a launched address opens, in place of the browser's own following of it.
/// Design: docs/design/platforms/web/controls.md#a-link
@MainActor
final class WebLinkView: WebDOMView {
    /// What a click does: the host layer opens the link's address.
    var onClicked: (() -> Void)?

    /// The address the tree gives it, and whether it can be chosen.
    private var address: String?
    private var enabled = true

    /// The layout its content stands in, in place of its words; nil for a link made for its words.
    /// Design: docs/design/host/tree.md#a-controls-content
    let contentLayout: WebLayoutView?

    /// A link; `holdsContent` makes it for the views it stands in place of its words, a click on them its own.
    init(holdsContent: Bool = false) {
        contentLayout = holdsContent ? WebLayoutView(arrangement: .single) : nil
        super.init(tag: "a")
        attribute("class", "stateui-link")
        if let contentLayout {
            contentLayout.setIgnoresInput(true)
            WebRelay.insert(contentLayout.node, into: node, at: 0)
            attribute("data-content", "")
        }
        // A hand moving over the link is the tree's, not the browser's drag of its address.
        attribute("draggable", "false")
        listen("click") { [weak self] in
            WebRelay.takeEvent()
            guard let self, enabled else { return }
            onClicked?()
        }
    }

    /// The address it stands for.
    func setDestination(_ address: String?) {
        self.address = address
        showAddress()
    }

    /// A link that cannot be chosen keeps its words, grayed, and no address.
    override func setEnabled(_ enabled: Bool) {
        self.enabled = enabled
        super.setEnabled(enabled)
        showAddress()
    }

    /// The address where the link can be chosen and the page may open it; none leaves it no address, and no stop of
    /// Tab's.
    private func showAddress() {
        attribute("href", enabled ? address.flatMap { WebFileToolkit.launches($0) ? $0 : nil } : nil)
    }

    /// Its words; holding content it shows that, never its words over it, and its words name it.
    func setText(_ text: String) {
        guard contentLayout == nil else { return attribute("aria-label", text.isEmpty ? nil : text) }
        WebRelay.setText(node, text)
    }

    /// Its words' color; nil for the browser's link color.
    func setColor(_ color: MemberValue?) {
        style("color", WebCSS.color(color))
    }

    override func release() {
        contentLayout?.release()
        super.release()
    }

    /// A link with an address is a link of itself.
    override var role: String? { nil }

    override var isControl: Bool { true }
}
