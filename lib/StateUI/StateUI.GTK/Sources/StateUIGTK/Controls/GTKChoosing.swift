// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUIHost
import CStateUIGTK

/// A picker as GTK shows it - a drop-down, a row of linked toggle buttons, a column of radio buttons or a bar of tabs -
/// written and heard alike.
/// Design: docs/design/views/controls.md#a-pickers-kind
@MainActor
protocol GTKChoosing: GTKView {
    /// What the picker does when the user selects an option, handed its place.
    var onSelectionChanged: ((Int) -> Void)? { get set }

    /// The selected option's place; nil while none is.
    var selectedIndex: Int? { get }

    /// The options offered, each by its words, as GTK holds them.
    var options: [String] { get }

    /// The options, each its words and its picture, then the selected one - written only where the tree changed it or the options changed.
    func setOptions(_ options: [ShownChoice], selectedIndex: Int, writeSelection: Bool)

    /// The style sheet's class the words take their look from.
    func setWordsClass(_ name: String?)

    /// Selects the option at `place` as the user does.
    func choose(_ place: Int)
}

extension GTKPickerView: GTKChoosing {
    var options: [String] {
        guard let model = gtk_drop_down_get_model(widget.opaque) else { return [] }
        return (0..<g_list_model_get_n_items(model)).map { String(cString: gtk_string_list_get_string(model, $0)) }
    }

    func choose(_ place: Int) {
        gtk_drop_down_set_selected(widget.opaque, guint(place))
    }
}
