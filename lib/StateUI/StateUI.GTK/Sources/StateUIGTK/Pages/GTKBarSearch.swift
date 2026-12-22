// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The search on an action bar, a page's foot's or a toolbar's in content: one row across the bar, the groups written
/// before the search, the search, the groups after it. The search is a field taking the bar's free room, or the
/// magnifier it folds into (`BarSearchFold`), which opens the field across the bar.
/// Design: docs/design/platforms/gtk/pages.md#a-search-on-an-action-bar
@MainActor
final class GTKBarSearch {
    /// The narrowest the bar's search stands as a field.
    static let least = 160.0

    /// The row, the bar's middle widget; and in it the groups at the bar's start, those before the search and after it.
    let row: GTKWidget
    let leading: GTKWidget
    let before: GTKWidget
    let after: GTKWidget

    /// The search's field, and the box it stands in, shown while the field is.
    let field: GTKSearchFieldView
    private let holder: GTKWidget

    /// The magnifier the search folds into, and the free room before it while it stands folded.
    let button = GTKButtonView(toggles: false)
    private let space: GTKWidget

    private var collapses = false
    private var fold = BarSearchFold()

    /// How it stands.
    private(set) var standing = BarSearchFold.Standing.field

    /// A search typed into `field`, telling `changed` as it may stand otherwise.
    init(_ field: GTKSearchFieldView, changed: @escaping () -> Void) {
        self.field = field
        let box = { (spacing: Int32) in gtk_box_new(GTK_ORIENTATION_HORIZONTAL, spacing)! }
        (row, leading, before, after, holder, space) = (box(12), box(12), box(12), box(12), box(0), box(0))
        g_object_ref_sink(row)
        gtk_widget_set_hexpand(row, 1)
        gtk_widget_set_hexpand(space, 1)
        gtk_widget_set_hexpand(holder, 1)
        gtk_widget_set_hexpand(field.widget, 1)
        gtk_button_set_icon_name(button.widget.of(GtkButton.self), "system-search-symbolic")
        gtk_widget_add_css_class(button.widget, "flat")
        for part in [leading, space, before, button.widget, holder, after] { gtk_box_append(row.of(GtkBox.self), part) }
        if let bar = gtk_widget_get_parent(field.widget),
           g_type_check_instance_is_a(bar.of(GTypeInstance.self), gtk_box_get_type()) != 0 {
            gtk_box_remove(bar.of(GtkBox.self), field.widget)
        }
        gtk_box_append(holder.of(GtkBox.self), field.widget)
        button.onClicked = { [weak self] in
            guard let self else { return }
            fold.open()
            changed()
            gtk_widget_grab_focus(self.field.widget)
        }
        field.onStandingChanged = { [weak self] letsKeyboardGo in
            guard let self else { return }
            if letsKeyboardGo || !self.field.holdsKeyboard { fold.letKeyboardGo(holding: self.field.text) }
            changed()
        }
    }

    isolated deinit {
        g_object_unref(row)
    }

    /// Takes whether it always collapses, and the words its magnifier says.
    func take(collapses: Bool, saying words: String) {
        self.collapses = collapses
        gtk_widget_set_tooltip_text(button.widget, words)
        gtk_widget_set_sensitive(button.widget, gtk_widget_get_sensitive(field.widget))
    }

    /// Stands it in a bar `width` wide, whose natural width `natural` answers.
    func stand(in width: Double, natural: () -> Double) {
        show(.folded)
        let room = width - natural() + Self.natural(button.widget)
        standing = fold.standing(room: room, least: Self.least, holdingWords: !field.text.isEmpty, collapses: collapses)
        show(standing)
    }

    /// Shows the row's parts as `standing` says.
    private func show(_ standing: BarSearchFold.Standing) {
        for part in [leading, before, after] { gtk_widget_set_visible(part, standing == .opened ? 0 : 1) }
        gtk_widget_set_visible(space, standing == .folded ? 1 : 0)
        gtk_widget_set_visible(button.widget, standing == .folded ? 1 : 0)
        gtk_widget_set_visible(holder, standing == .folded ? 0 : 1)
    }

    /// How wide `widget` asks to stand.
    static func natural(_ widget: GTKWidget) -> Double {
        var least: Int32 = 0
        var natural: Int32 = 0
        gtk_widget_measure(widget, GTK_ORIENTATION_HORIZONTAL, -1, &least, &natural, nil, nil)
        return Double(natural)
    }

    /// Lets go of its field, which leaves the bar.
    func release() {
        field.onStandingChanged = nil
        gtk_widget_set_hexpand(field.widget, 0)
        if gtk_widget_get_parent(field.widget) == holder { gtk_box_remove(holder.of(GtkBox.self), field.widget) }
    }
}
