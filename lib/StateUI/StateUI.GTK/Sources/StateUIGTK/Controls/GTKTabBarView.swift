// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUIHost
import CStateUIGTK

/// A bar of tabs: libadwaita's toggle group, round, its tabs as wide as one another - a tabbed view's beneath its header bar,
/// and a picker's standing by itself, on the theme's ground of what floats.
/// Design: docs/design/platforms/gtk/pages.md#tabs
@MainActor
final class GTKTabBarView: GTKView, GTKChoosing {
    var onSelectionChanged: ((Int) -> Void)?

    /// The tabs and the selection as the tree last wrote them (`PickerOptions`).
    private var written = PickerOptions()

    private var wordsClass: String?

    init(floats: Bool) {
        super.init { _ in adw_toggle_group_new() }
        gtk_widget_add_css_class(widget, "round")
        if floats { gtk_widget_add_css_class(widget, GTKStyleSheet.floatingBar) }
        adw_toggle_group_set_homogeneous(widget.opaque, 1)
        notify("active") { _, _, data in
            MainActor.assumeIsolated {
                guard !ProgramWrite.isWriting, let view = GTKView.find(viewNumber(data)) as? GTKTabBarView,
                      let selectedIndex = view.selectedIndex
                else { return }
                view.onSelectionChanged?(selectedIndex)
            }
        }
    }

    var selectedIndex: Int? {
        let place = adw_toggle_group_get_active(widget.opaque)
        return place == GTK_INVALID_LIST_POSITION ? nil : Int(place)
    }

    var options: [String] { written.options.map(\.words) }

    func setOptions(_ options: [ShownChoice], selectedIndex: Int, writeSelection: Bool) {
        let write = written.write(options, selectedIndex: selectedIndex, selectedIndexChanged: writeSelection)
        ProgramWrite.perform {
            if let shown = write.options {
                adw_toggle_group_remove_all(widget.opaque)
                for option in shown { adw_toggle_group_add(widget.opaque, Self.tab(option)) }
                invalidateMeasure()
            }
            guard write.writesSelection else { return }
            adw_toggle_group_set_active(
                widget.opaque, write.selectedIndex.map { guint($0) } ?? guint(GTK_INVALID_LIST_POSITION))
        }
    }

    /// A tab showing `option`: words alone libadwaita's own label, a picture's face with the room it gives one.
    private static func tab(_ option: ShownChoice) -> OpaquePointer? {
        let tab = adw_toggle_new()
        guard option.picture != nil else {
            adw_toggle_set_label(tab, option.words)
            return tab
        }
        let face = GTKChoiceFace.make(option)
        gtk_widget_set_halign(face, GTK_ALIGN_CENTER)
        let inset: Int32 = option.showsWords ? 12 : 6
        gtk_widget_set_margin_start(face, inset)
        gtk_widget_set_margin_end(face, inset)
        adw_toggle_set_child(tab, face)
        return tab
    }

    func choose(_ place: Int) {
        guard written.options.indices.contains(place) else { return }
        adw_toggle_group_set_active(widget.opaque, guint(place))
    }

    func setWordsClass(_ name: String?) {
        swapClass(&wordsClass, to: name)
        invalidateMeasure()
    }

    override func detach() {
        super.detach()
        onSelectionChanged = nil
    }
}
