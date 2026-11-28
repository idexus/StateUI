// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A picker offering its values as segments or as radio buttons: a `radiogroup` - a row of buttons marked as radios,
/// the one selected checked, or a column of the browser's radio buttons in their labels.
/// Design: docs/design/platforms/web/controls.md#a-pickers-segments-and-radio-buttons
@MainActor
final class WebChoiceGroupView: WebDOMView, WebChoosing {
    var onSelectionChanged: (Int) -> Void = { _ in }

    /// Whether the values stand as segments rather than as radio buttons.
    private let segmented: Bool

    /// Each value's own element - a segment, or a radio button's label - and a radio button's input.
    private var options: [WebDOMView] = []
    private var inputs: [WebDOMView] = []
    private var captions: [WebDOMView] = []
    private var written = PickerOptions()

    /// Whether the user may select: every value offered takes it, those offered later too.
    private var enabled = true

    init(segmented: Bool) {
        self.segmented = segmented
        super.init(tag: "div")
        attribute("role", "radiogroup")
        attribute("class", segmented ? "stateui-segments" : "stateui-radios")
    }

    override var role: String? { nil }

    override var isControl: Bool { true }

    func setText(_ text: String) {}

    func setOptions(_ options: [String], selectedIndex: Int, writeSelection: Bool, title words: String?) {
        let write = written.write(options, selectedIndex: selectedIndex, selectedIndexChanged: writeSelection)
        if let shown = write.options { offer(shown) }
        if write.writesSelection { mark(write.selectedIndex) }
    }

    /// Stands an element for each of `shown`, in order, each selecting its value as the user clicks it.
    private func offer(_ shown: [String]) {
        releaseChoices()
        for (place, words) in shown.enumerated() {
            if segmented {
                let segment = WebDOMView(tag: "button")
                segment.attribute("type", "button")
                segment.attribute("role", "radio")
                segment.attribute("class", "stateui-segment")
                WebRelay.setText(segment.node, words)
                segment.listen("click") { [weak self] in self?.userSelected(place) }
                options.append(segment)
            } else {
                let label = WebDOMView(tag: "label")
                let input = WebDOMView(tag: "input")
                let caption = WebDOMView(tag: "span")
                label.attribute("class", "stateui-radio")
                input.attribute("type", "radio")
                WebRelay.setText(caption.node, words)
                WebRelay.insert(input.node, into: label.node, at: 0)
                WebRelay.insert(caption.node, into: label.node, at: 1)
                input.listen("change") { [weak self] in self?.userSelected(place) }
                options.append(label)
                inputs.append(input)
                captions.append(caption)
            }
            WebRelay.insert(options[place].node, into: node, at: place)
        }
        showEnabled()
    }

    /// The user selected the value at `place`.
    private func userSelected(_ place: Int) {
        mark(place)
        onSelectionChanged(place)
    }

    /// Checks the value at `selectedIndex`, none for nil, and no other.
    private func mark(_ selectedIndex: Int?) {
        for (place, choice) in options.enumerated() {
            if segmented {
                choice.attribute("aria-checked", place == selectedIndex ? "true" : "false")
            } else {
                WebRelay.setFlag(inputs[place].node, "checked", place == selectedIndex)
            }
        }
    }

    override func setEnabled(_ enabled: Bool) {
        self.enabled = enabled
        showEnabled()
    }

    private func showEnabled() {
        for choice in segmented ? options : inputs { choice.attribute("disabled", enabled ? nil : "") }
        for label in segmented ? [] : options { label.attribute("aria-disabled", enabled ? nil : "true") }
    }

    private func releaseChoices() {
        for view in inputs + captions + options { view.release() }
        (options, inputs, captions) = ([], [], [])
    }

    override func release() {
        releaseChoices()
        super.release()
    }
}
