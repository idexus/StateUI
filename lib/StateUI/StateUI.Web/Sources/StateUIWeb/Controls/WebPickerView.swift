// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A Picker: the browser's `<select>`, its title an `<option>` first - shown in the field while nothing is selected,
/// left out of the open list - then an `<option>` for each option, its words, saying the option the user selects.
/// Design: docs/design/platforms/web/controls.md#a-picker
@MainActor
final class WebPickerView: WebDOMView, WebWordsView {
    /// The user selected the option at this place.
    var onSelectionChanged: (Int) -> Void = { _ in }

    private let title = WebDOMView(tag: "option")
    private var options: [WebDOMView] = []
    private var written = PickerOptions()

    init() {
        super.init(tag: "select")
        for name in ["hidden", "disabled"] { title.attribute(name, "") }
        title.attribute("value", "")
        WebRelay.insert(title.node, into: node, at: 0)
        listen("change") { [weak self] in
            guard let self else { return }
            onSelectionChanged(Int(WebRelay.number(of: node, "selectedIndex")) - 1)
        }
    }

    override var role: String? { nil }

    override var isControl: Bool { true }

    /// The options and the tree's selection, each written only where the tree changed it, and the title.
    func setOptions(_ options: [ShownChoice], selectedIndex: Int, writeSelection: Bool, title words: String?) {
        WebRelay.setText(title.node, words ?? "")
        let write = written.write(options, selectedIndex: selectedIndex, selectedIndexChanged: writeSelection)
        if let shown = write.options {
            for option in self.options { option.release() }
            self.options = shown.enumerated().map { index, choice in
                let option = WebDOMView(tag: "option")
                WebRelay.setText(option.node, choice.words)
                WebRelay.insert(option.node, into: node, at: index + 1)
                return option
            }
        }
        guard write.writesSelection else { return }
        WebRelay.setNumber(node, "selectedIndex", Double((write.selectedIndex ?? -1) + 1))
    }

    override func setEnabled(_ enabled: Bool) {
        attribute("disabled", enabled ? nil : "")
    }

    override func release() {
        for option in options { option.release() }
        title.release()
        super.release()
    }
}
