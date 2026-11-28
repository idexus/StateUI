// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUIHost
import CStateUIGTK

/// A Picker: a `GtkDropDown` over a list of its options' words, the selected one shown on its button.
/// Design: docs/design/platforms/gtk/controls.md#a-picker
@MainActor
final class GTKPickerView: GTKView {
    /// What the picker does when the user selects an option, handed its place.
    var onSelectionChanged: ((Int) -> Void)?

    /// The options and the selection as the tree last wrote them (`PickerOptions`).
    private var written = PickerOptions()

    private var wordsClass: String?

    init() {
        super.init { _ in gtk_drop_down_new(nil, nil) }
        notify("selected") { _, _, data in
            MainActor.assumeIsolated {
                guard let view = GTKView.find(viewNumber(data)) as? GTKPickerView, let selectedIndex = view.selectedIndex else { return }
                view.onSelectionChanged?(selectedIndex)
            }
        }
    }

    /// The selected option's place; nil while none is.
    var selectedIndex: Int? {
        let place = gtk_drop_down_get_selected(widget.opaque)
        return place == GTK_INVALID_LIST_POSITION ? nil : Int(place)
    }

    /// The options, then the selected one - written only where the tree changed it or the options changed, so
    /// the user's selection is never argued with; less than 0 selects none.
    func setOptions(_ options: [String], selectedIndex: Int, writeSelection: Bool) {
        let write = written.write(options, selectedIndex: selectedIndex, selectedIndexChanged: writeSelection)
        if let options = write.options {
            let list = withCStrings(options) { gtk_string_list_new($0) }
            gtk_drop_down_set_model(widget.opaque, list)
            g_object_unref(UnsafeMutableRawPointer(list))
        }
        guard write.writesSelection else { return }
        gtk_drop_down_set_selected(widget.opaque, write.selectedIndex.map { guint($0) } ?? guint(GTK_INVALID_LIST_POSITION))
    }

    /// The style sheet's class the button's words take their look from.
    func setWordsClass(_ name: String?) {
        swapClass(&wordsClass, to: name)
        invalidateMeasure()
    }

    override func detach() {
        super.detach()
        onSelectionChanged = nil
    }
}
