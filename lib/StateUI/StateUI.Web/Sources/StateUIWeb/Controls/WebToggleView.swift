// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A toggle as a switch: the browser's checkbox with the role of a switch, drawn as one; as a check box: the checkbox
/// as it is. Each stands in a `<label>` that takes the view's frame, so a click anywhere in the frame turns it, and
/// says when the user turns it: alone, at its own size in the middle; with words, a switch at the end after them,
/// a box at the start before them.
/// Design: docs/design/platforms/web/controls.md#toggles
@MainActor
final class WebToggleView: WebDOMView {
    private let box = WebDOMView(tag: "input")

    /// The words it says beside it, which name it.
    let caption = WebDOMView(tag: "span")

    /// The user turned it, to on or off.
    var onToggled: (Bool) -> Void = { _ in }

    /// The form it is made as: a switch, or a box that is ticked.
    let form: ToggleForm

    /// The layout its content stands in, where its words stand; nil for a toggle made for its words.
    /// Design: docs/design/host/layout.md#a-toggles-content
    let contentLayout: WebLayoutView?

    /// A switch, or a box; `holdsContent` makes it for the views it stands in place of its words, a click on them
    /// the label's, which turns it.
    init(switch isSwitch: Bool, holdsContent: Bool = false) {
        form = isSwitch ? .switch : .checkbox
        contentLayout = holdsContent ? WebLayoutView(arrangement: .single) : nil
        super.init(tag: "label")
        attribute("class", "stateui-toggle")
        box.attribute("type", "checkbox")
        if isSwitch {
            box.attribute("role", "switch")
            box.attribute("class", "stateui-switch")
        }
        WebRelay.insert(box.node, into: node, at: 0)
        WebRelay.insert(caption.node, into: node, at: isSwitch ? 0 : 1)
        if let contentLayout {
            contentLayout.setIgnoresInput(true)
            WebRelay.insert(contentLayout.node, into: node, at: isSwitch ? 0 : 2)
            attribute("data-content", "")
        }
        box.listen("change") { [weak self] in
            guard let self else { return }
            onToggled(WebRelay.flag(of: box.node, "checked"))
        }
    }

    override var role: String? { nil }

    override var isControl: Bool { true }

    override var named: WebDOMView { box }

    func setOn(_ on: Bool) {
        WebRelay.setFlag(box.node, "checked", on)
    }

    /// Turns it as the user's click does: the box's own click flips it, and its `change` reports the turn.
    func turnAsTheUser() {
        WebRelay.callMethod(box.node, "click")
    }

    /// The words it says beside it, in their font and color; empty words, or words out of sight, show none.
    func setWords(_ words: String, look: TextLook) {
        self.words = words
        WebRelay.setText(caption.node, words)
        for (name, value) in WebCSS.font(look) { caption.style(name, value) }
        showWords()
    }

    /// Whether its words stand beside it, as `face` shows them; out of sight they name it still
    /// (`MountedElement.accessibilityDescription`).
    func setFace(_ face: ToggleFace<HostPicture>) {
        wordsShown = face.shown(isOn: false).text
        showWords()
    }

    private var words = ""
    private var wordsShown = true

    private func showWords() {
        caption.attribute("hidden", wordsShown && contentLayout == nil ? nil : "")
        attribute("data-words", words.isEmpty || !wordsShown ? nil : "")
    }

    override func setEnabled(_ enabled: Bool) {
        box.attribute("disabled", enabled ? nil : "")
        attribute("aria-disabled", enabled ? nil : "true")
    }

    /// The color it shows when on; nil for the page's accent.
    func setTint(_ tint: MemberValue?) {
        style("accent-color", WebCSS.color(tint))
        style("--stateui-on", WebCSS.color(tint))
    }

    override func release() {
        box.release()
        caption.release()
        contentLayout?.release()
        super.release()
    }
}
