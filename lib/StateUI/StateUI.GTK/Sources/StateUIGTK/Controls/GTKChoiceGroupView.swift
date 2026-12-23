// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUIHost
import CStateUIGTK

/// A picker offering its values as segments or as radio buttons: a row of GTK's toggle buttons, linked, or a column
/// of its check buttons drawn as radio buttons - each set grouped, so GTK keeps one active.
/// Design: docs/design/platforms/gtk/controls.md#a-pickers-segments-and-radio-buttons
@MainActor
final class GTKChoiceGroupView: GTKView, GTKChoosing {
    var onSelectionChanged: ((Int) -> Void)?

    /// Whether the values stand as segments rather than as radio buttons.
    private let segmented: Bool

    /// A button for each value, in order.
    private var buttons: [GTKWidget] = []

    /// The options and the selection as the tree last wrote them (`PickerOptions`).
    private var written = PickerOptions()

    private var wordsClass: String?

    init(segmented: Bool) {
        self.segmented = segmented
        super.init { _ in
            gtk_box_new(segmented ? GTK_ORIENTATION_HORIZONTAL : GTK_ORIENTATION_VERTICAL, segmented ? 0 : 6)
        }
        if segmented { gtk_widget_add_css_class(widget, "linked") }
    }

    var selectedIndex: Int? { buttons.firstIndex(where: isActive) }

    var options: [String] { written.options.map(\.words) }

    func setOptions(_ options: [ShownChoice], selectedIndex: Int, writeSelection: Bool) {
        let write = written.write(options, selectedIndex: selectedIndex, selectedIndexChanged: writeSelection)
        if let shown = write.options { offer(shown) }
        guard write.writesSelection else { return }
        for (place, button) in buttons.enumerated() { setActive(button, place == write.selectedIndex) }
    }

    /// A button for each of `shown`, in order, the first leading the group the others join.
    private func offer(_ shown: [ShownChoice]) {
        for button in buttons { gtk_box_remove(widget.of(GtkBox.self), button) }
        buttons = shown.map(button)
        for button in buttons {
            if let leader = buttons.first, button != leader {
                if segmented {
                    gtk_toggle_button_set_group(button.of(GtkToggleButton.self), leader.of(GtkToggleButton.self))
                } else {
                    gtk_check_button_set_group(button.of(GtkCheckButton.self), leader.of(GtkCheckButton.self))
                }
            }
            gtk_box_append(widget.of(GtkBox.self), button)
            connectSignal(UnsafeMutableRawPointer(button), "toggled", number: number) { _, data in
                MainActor.assumeIsolated {
                    guard let view = GTKView.find(viewNumber(data)) as? GTKChoiceGroupView else { return }
                    view.toggled()
                }
            }
        }
    }

    /// The button showing `option`: GTK's own label where it is words alone.
    private func button(_ option: ShownChoice) -> GTKWidget {
        guard let padded = GTKChoiceFace.buttonClass(option) else {
            return segmented
                ? gtk_toggle_button_new_with_label(option.words)! : gtk_check_button_new_with_label(option.words)!
        }
        let button = segmented ? gtk_toggle_button_new()! : gtk_check_button_new()!
        let face = GTKChoiceFace.make(option)
        if segmented {
            gtk_button_set_child(button.of(GtkButton.self), face)
            gtk_widget_add_css_class(button, padded)
        } else {
            gtk_check_button_set_child(button.of(GtkCheckButton.self), face)
        }
        return button
    }

    /// A button turned on or off: the one now on is the selection.
    private func toggled() {
        guard let selectedIndex else { return }
        onSelectionChanged?(selectedIndex)
    }

    func choose(_ place: Int) {
        guard buttons.indices.contains(place) else { return }
        setActive(buttons[place], true)
    }

    func setWordsClass(_ name: String?) {
        swapClass(&wordsClass, to: name)
        invalidateMeasure()
    }

    private func isActive(_ button: GTKWidget) -> Bool {
        segmented
            ? gtk_toggle_button_get_active(button.of(GtkToggleButton.self)) != 0
            : gtk_check_button_get_active(button.of(GtkCheckButton.self)) != 0
    }

    private func setActive(_ button: GTKWidget, _ active: Bool) {
        if segmented {
            gtk_toggle_button_set_active(button.of(GtkToggleButton.self), active ? 1 : 0)
        } else {
            gtk_check_button_set_active(button.of(GtkCheckButton.self), active ? 1 : 0)
        }
    }

    override func detach() {
        super.detach()
        onSelectionChanged = nil
    }
}
