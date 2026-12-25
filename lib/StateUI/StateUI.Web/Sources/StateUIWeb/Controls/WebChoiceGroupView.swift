// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A picker offering its values as segments, as a bar of tabs or as radio buttons: a `radiogroup` - a row of buttons marked
/// as radios, the one selected checked, or a column of the browser's radio buttons in their labels.
/// Design: docs/design/platforms/web/controls.md#a-pickers-segments-and-radio-buttons
@MainActor
final class WebChoiceGroupView: WebDOMView, WebChoosing {
    var onSelectionChanged: (Int) -> Void = { _ in }

    /// Whether the values stand as a row of buttons - segments, a bar's tabs - rather than as radio buttons, and the class
    /// each wears.
    private let inARow: Bool
    private let choiceClass: String

    /// Each value's own element - a segment, or a radio button's label - and a radio button's input.
    private var options: [WebDOMView] = []
    private var inputs: [WebDOMView] = []
    private var faces: [WebChoiceFace] = []
    private var written = PickerOptions()

    /// Whether the user may select: every value offered takes it, those offered later too.
    private var enabled = true

    /// The group of a picker of `kind`, which is no menu.
    init(_ kind: PickerKind) {
        inARow = kind != .radio
        choiceClass = kind == .tabBar ? "stateui-tab" : kind == .segmented ? "stateui-segment" : "stateui-radio"
        super.init(tag: "div")
        writeRole()
        attribute("class", kind == .tabBar ? "stateui-tab-bar" : kind == .segmented ? "stateui-segments" : "stateui-radios")
    }

    override var role: String? { "radiogroup" }

    override var isControl: Bool { true }

    func setText(_ text: String) {}

    func setOptions(_ options: [ShownChoice], selectedIndex: Int, writeSelection: Bool, title words: String?) {
        let before = written.options
        let write = written.write(options, selectedIndex: selectedIndex, selectedIndexChanged: writeSelection)
        if let shown = write.options {
            // The same values said otherwise keep their elements, and the keyboard with them; another value in one's place gets
            // its own, so a press begun on the old one chooses nothing.
            if before.elementsEqual(shown, by: { $0.number == $1.number }) {
                zip(faces, shown).forEach { $0.show($1) }
            } else {
                offer(shown)
            }
        }
        if write.writesSelection { mark(write.selectedIndex) }
    }

    /// Stands an element for each of `shown`, in order, each selecting its value as the user clicks it.
    private func offer(_ shown: [ShownChoice]) {
        releaseChoices()
        for (place, choice) in shown.enumerated() {
            let option = WebDOMView(tag: inARow ? "button" : "label")
            option.attribute("class", choiceClass)
            if inARow {
                option.attribute("type", "button")
                option.attribute("role", "radio")
                option.listen("click") { [weak self] in self?.userSelected(place) }
                faces.append(WebChoiceFace(on: option))
            } else {
                let input = WebDOMView(tag: "input")
                input.attribute("type", "radio")
                WebRelay.insert(input.node, into: option.node, at: 0)
                input.listen("change") { [weak self] in self?.userSelected(place) }
                inputs.append(input)
                faces.append(WebChoiceFace(on: option, naming: input, after: 1))
            }
            faces[place].show(choice)
            options.append(option)
            WebRelay.insert(option.node, into: node, at: place)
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
            if inARow {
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
        for choice in inARow ? options : inputs { choice.attribute("disabled", enabled ? nil : "") }
        for label in inARow ? [] : options { label.attribute("aria-disabled", enabled ? nil : "true") }
    }

    private func releaseChoices() {
        for face in faces { face.release() }
        for view in inputs + options { view.release() }
        (options, inputs, faces) = ([], [], [])
    }

    override func release() {
        releaseChoices()
        super.release()
    }
}
