// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A button that stays pressed while it is on - a toggle's form on a toolbar: the page's own button, its state said to
/// assistive technology (`aria-pressed`), its words in it; a click turns it and says so.
/// Design: docs/design/platforms/web/controls.md#toggles
@MainActor
final class WebToggleButtonView: WebDOMView {
    /// The words it says, which name it.
    let caption = WebDOMView(tag: "span")

    var onToggled: (Bool) -> Void = { _ in }

    /// Whether it stands pressed.
    private(set) var isOn = false

    private var words = ""
    private var wordsShown = true

    init() {
        super.init(tag: "button")
        attribute("type", "button")
        attribute("class", "stateui-button stateui-toggle-button")
        attribute("aria-pressed", "false")
        WebRelay.insert(caption.node, into: node, at: 0)
        listen("click") { [weak self] in
            guard let self else { return }
            isOn.toggle()
            attribute("aria-pressed", isOn ? "true" : "false")
            onToggled(isOn)
        }
    }

    override var isControl: Bool { true }

    override func setEnabled(_ enabled: Bool) {
        attribute("disabled", enabled ? nil : "")
    }

    override func release() {
        caption.release()
        super.release()
    }
}

extension WebToggleButtonView: WebToggling {
    var form: ToggleForm { .button }

    func setOn(_ on: Bool) {
        isOn = on
        attribute("aria-pressed", on ? "true" : "false")
    }

    func turnAsTheUser() {
        WebRelay.callMethod(node, "click")
    }

    func setWords(_ words: String, color: MemberValue?) {
        self.words = words
        WebRelay.setText(caption.node, words)
        caption.style("color", WebCSS.color(color))
        setWordsShown(wordsShown)
    }

    func setWordsShown(_ shown: Bool) {
        wordsShown = shown
        caption.attribute("hidden", shown ? nil : "")
        attribute("aria-label", shown || words.isEmpty ? nil : words)
    }

    func setTint(_ tint: MemberValue?) {
        style("--stateui-on", WebCSS.color(tint))
    }
}
