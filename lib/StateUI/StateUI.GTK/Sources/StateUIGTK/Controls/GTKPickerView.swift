// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUIHost
import CStateUIGTK

/// A Picker: a `GtkDropDown` over a list of its options' words, the selected one shown on its button - with their pictures,
/// by rows of the host's own, where they have any.
/// Design: docs/design/platforms/gtk/controls.md#a-picker
@MainActor
final class GTKPickerView: GTKView {
    /// What the picker does when the user selects an option, handed its place.
    var onSelectionChanged: ((Int) -> Void)?

    /// The options and the selection as the tree last wrote them (`PickerOptions`).
    private var written = PickerOptions()

    private var wordsClass: String?

    /// The rows GTK made the drop-down with, of words alone, which it takes back from nobody but the host: it draws nothing
    /// without a factory.
    private let ownRows: OpaquePointer?

    init() {
        let made = gtk_drop_down_new(nil, nil)
        ownRows = made.flatMap { gtk_drop_down_get_factory($0.opaque) }
        if let ownRows { g_object_ref(UnsafeMutableRawPointer(ownRows)) }
        super.init { _ in made }
        notify("selected") { _, _, data in
            MainActor.assumeIsolated {
                guard let view = GTKView.find(viewNumber(data)) as? GTKPickerView else { return }
                view.markSelected()
                guard let selectedIndex = view.selectedIndex else { return }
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
    func setOptions(_ options: [ShownChoice], selectedIndex: Int, writeSelection: Bool) {
        let write = written.write(options, selectedIndex: selectedIndex, selectedIndexChanged: writeSelection)
        if let options = write.options {
            showPictures(options.contains { $0.picture != nil })
            let list = withCStrings(options.map(\.words)) { gtk_string_list_new($0) }
            gtk_drop_down_set_model(widget.opaque, list)
            g_object_unref(UnsafeMutableRawPointer(list))
        }
        guard write.writesSelection else { return }
        gtk_drop_down_set_selected(widget.opaque, write.selectedIndex.map { guint($0) } ?? guint(GTK_INVALID_LIST_POSITION))
    }

    // MARK: - Options with pictures

    /// The check of each of the open list's rows, and the place it stands at.
    private var checks: [OpaquePointer: (check: GTKWidget, place: Int)] = [:]

    /// Has the button and the list show the host's own rows, or GTK's, of words alone.
    /// Design: docs/design/platforms/gtk/controls.md#a-choices-picture
    private func showPictures(_ shows: Bool) {
        checks = [:]
        let field = shows ? gtk_signal_list_item_factory_new() : nil
        let list = shows ? gtk_signal_list_item_factory_new() : nil
        if let field, let list {
            connectSignal(UnsafeMutableRawPointer(field), "bind", number: number) { (_: UnsafeMutableRawPointer?, item: UnsafeMutableRawPointer?, data: gpointer?) in
                MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKPickerView)?.bindField(item) }
            }
            connectSignal(UnsafeMutableRawPointer(list), "bind", number: number) { (_: UnsafeMutableRawPointer?, item: UnsafeMutableRawPointer?, data: gpointer?) in
                MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKPickerView)?.bindRow(item) }
            }
            connectSignal(UnsafeMutableRawPointer(list), "unbind", number: number) { (_: UnsafeMutableRawPointer?, item: UnsafeMutableRawPointer?, data: gpointer?) in
                MainActor.assumeIsolated {
                    guard let item else { return }
                    (GTKView.find(viewNumber(data)) as? GTKPickerView)?.checks[OpaquePointer(item)] = nil
                }
            }
        }
        gtk_drop_down_set_factory(widget.opaque, field ?? ownRows)
        gtk_drop_down_set_list_factory(widget.opaque, list)
        for factory in [field, list] { factory.map { g_object_unref(UnsafeMutableRawPointer($0)) } }
    }

    /// The option `item` shows, as the button says it.
    private func bindField(_ item: UnsafeMutableRawPointer?) {
        guard let item, let option = option(of: item) else { return }
        let face = GTKChoiceFace.make(option.shown)
        // Where GTK's own words start: the button gives its child the whole of its width.
        gtk_widget_set_halign(face, GTK_ALIGN_START)
        gtk_list_item_set_child(OpaquePointer(item), face)
    }

    /// The option `item` shows as a row of the open list: read, and checked where it is selected, as GTK's own is.
    private func bindRow(_ item: UnsafeMutableRawPointer?) {
        guard let item, let option = option(of: item) else { return }
        let row = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 6)!
        let check = gtk_image_new_from_icon_name("object-select-symbolic")!
        gtk_widget_set_hexpand(check, 1)
        gtk_widget_set_halign(check, GTK_ALIGN_END)
        gtk_box_append(row.of(GtkBox.self), GTKChoiceFace.make(option.shown, asRead: true))
        gtk_box_append(row.of(GtkBox.self), check)
        gtk_list_item_set_child(OpaquePointer(item), row)
        checks[OpaquePointer(item)] = (check, option.place)
        markSelected()
    }

    private func option(of item: UnsafeMutableRawPointer) -> (shown: ShownChoice, place: Int)? {
        let place = Int(gtk_list_item_get_position(OpaquePointer(item)))
        return written.options.indices.contains(place) ? (written.options[place], place) : nil
    }

    private func markSelected() {
        for (check, place) in checks.values { gtk_widget_set_opacity(check, place == selectedIndex ? 1 : 0) }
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

    isolated deinit {
        if let ownRows { g_object_unref(UnsafeMutableRawPointer(ownRows)) }
    }
}
