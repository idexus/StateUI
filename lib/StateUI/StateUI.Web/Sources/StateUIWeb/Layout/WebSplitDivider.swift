// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A focusable window separator. Its rule or custom appearance is clipped inside the larger pointer target.
@MainActor
final class WebSplitDivider: WebLayoutView {
    private let rule = WebDOMView(tag: "div")
    private var info: SplitDividerInfo?

    init() {
        super.init(arrangement: .single)
        attribute("class", "stateui-split-divider")
        style("position", "absolute")
        style("display", "block")
        style("touch-action", "none")
        rule.style("position", "absolute")
        rule.style("background-color", "GrayText")
        rule.style("pointer-events", "none")
        rule.attribute("aria-hidden", "true")
        WebRelay.insert(rule.node, into: node, at: 0)
    }

    override var role: String? { "separator" }

    override func setAccessibility(_ description: AccessibilityDescription) {
        var spoken = description
        if spoken.role == .adjustable { spoken.role = nil }
        super.setAccessibility(spoken)
    }

    func update(_ info: SplitDividerInfo?, controls: String?, label: String?, hasDecoration: Bool) {
        self.info = info
        guard let info else {
            setShown(false)
            return
        }
        setShown(true)
        attribute("role", role)
        attribute("aria-orientation", info.orientation == .vertical ? "vertical" : "horizontal")
        attribute("aria-label", label)
        attribute("aria-controls", controls)
        attribute("aria-valuemin", WebCSS.number(info.minimum))
        attribute("aria-valuemax", WebCSS.number(info.maximum))
        attribute("aria-valuenow", WebCSS.number(info.value))
        attribute("tabindex", info.isAdjustable ? "0" : "-1")
        attribute("aria-disabled", info.isAdjustable ? nil : "true")
        style("cursor", !info.isAdjustable ? nil : info.orientation == .vertical ? "col-resize" : "row-resize")
        rule.setShown(!hasDecoration)
        rule.placeDOMFrame(info.line(thickness: 1))
        for child in children { place(child, LayoutValues()) }
    }

    override func place(_ view: WebDOMView, _ values: LayoutValues) {
        guard let info else { return }
        view.placeDOMFrame(info.decoration)
        view.style("overflow", "hidden")
        view.style("pointer-events", "none")
        view.attribute("aria-hidden", "true")
        view.attribute("inert", "")
    }

    override func release() {
        rule.release()
        super.release()
    }
}
