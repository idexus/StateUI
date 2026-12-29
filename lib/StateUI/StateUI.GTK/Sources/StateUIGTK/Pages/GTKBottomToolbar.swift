// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A page's bar at its foot (`.toolbar(.bottom)`): GNOME's action bar beneath the page, its leading groups at its
/// start, the rest at its end and a More menu of those placed behind it - its buttons the header bar's.
/// Design: docs/design/platforms/gtk/pages.md#the-bar-at-the-foot
@MainActor
final class GTKBottomToolbar: SearchHolding {
    let widget: GTKWidget
    private let start: GTKWidget
    private let end: GTKWidget
    private let more: GTKWidget
    private let moreList: GTKWidget
    private let itemHeight = gtk_size_group_new(GTK_SIZE_GROUP_VERTICAL)!

    /// The bar's search; nil for none. And the width it last stood in.
    private(set) var search: GTKBarSearch?
    private var width = 0.0

    /// What it shows, as it was last drawn.
    private(set) var actions = GTKBottomToolbarActions()

    /// The buttons of the actions on the bar in reading order, its words, and the buttons behind More.
    private(set) var buttons: [GTKButtonView] = []
    private(set) var labels: [GTKBarLabel] = []
    private(set) var overflowButtons: [GTKButtonView] = []

    init() {
        widget = gtk_action_bar_new()!
        g_object_ref_sink(widget)
        start = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 12)!
        end = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 12)!
        gtk_action_bar_pack_start(widget.opaque, start)
        gtk_action_bar_pack_end(widget.opaque, end)
        // Held of its own: it leaves the end's box each time the bar is drawn again.
        more = gtk_menu_button_new()!
        g_object_ref_sink(more)
        gtk_menu_button_set_icon_name(more.opaque, "view-more-symbolic")
        // A status-only bar follows the theme's button height, even while More is off the bar.
        gtk_size_group_add_widget(itemHeight, more)
        gtk_widget_set_tooltip_text(more, CoreLink().chromeWords.more)
        moreList = gtk_box_new(GTK_ORIENTATION_VERTICAL, 0)!
        let popover = gtk_popover_new()!
        gtk_popover_set_child(popover.of(GtkPopover.self), moreList)
        gtk_menu_button_set_popover(more.opaque, popover)
    }

    isolated deinit {
        g_object_unref(UnsafeMutableRawPointer(itemHeight))
        g_object_unref(more)
        g_object_unref(widget)
    }

    /// Shows `next`, drawing it again only where it draws otherwise; else takes its actions again.
    func show(_ next: GTKBottomToolbarActions) {
        defer { actions = next }
        guard !next.draws(like: actions) || drawsAgain else {
            for (button, action) in zip(buttons, (next.leading + next.trailing).joined().filter { !$0.isLabel }) {
                button.performs(action)
            }
            for (button, action) in zip(overflowButtons, next.overflow.joined()) {
                button.performs(action, closing: closeMore)
            }
            return
        }
        drawsAgain = false
        let inset: Int32 = next.inSidebar ? 8 : 0
        gtk_widget_set_margin_start(start, inset)
        gtk_widget_set_margin_end(end, inset)
        for edge in [start, end] {
            while let child = gtk_widget_get_first_child(edge) { gtk_box_remove(edge.of(GtkBox.self), child) }
        }
        (buttons, labels) = ([], [])
        hold(next.search)
        let place = next.search?.place ?? 0
        // With a search the groups stand in its row, before it and after it.
        let runs = search.map { search in
            [(search.leading, next.leading), (search.before, Array(next.trailing.prefix(place))),
             (search.after, Array(next.trailing.dropFirst(place)))]
        } ?? [(start, next.leading), (end, next.trailing)]
        for (edge, groups) in runs {
            for group in groups {
                let (box, joined) = GTKPageBars.box(of: group, on: .bottom)
                for action in group {
                    if action.isLabel {
                        let label = GTKBarLabel(action)
                        if next.inSidebar { gtk_widget_add_css_class(label.words, TextRole.caption.adwaitaClass) }
                        gtk_size_group_add_widget(itemHeight, label.widget)
                        gtk_box_append(box.of(GtkBox.self), label.widget)
                        labels.append(label)
                    } else {
                        let button = GTKButtonView.action(action, joined: joined)
                        gtk_box_append(box.of(GtkBox.self), button.widget)
                        buttons.append(button)
                    }
                }
                gtk_box_append(edge.of(GtkBox.self), box)
            }
        }
        while let row = gtk_widget_get_first_child(moreList) { gtk_box_remove(moreList.of(GtkBox.self), row) }
        // Each group a section of the menu, a line between one and the next.
        overflowButtons = next.overflow.enumerated().flatMap { index, group in
            if index > 0 { gtk_box_append(moreList.of(GtkBox.self), gtk_separator_new(GTK_ORIENTATION_HORIZONTAL)) }
            return group.map { action in
                let button = GTKButtonView.action(action, inMenu: true)
                button.performs(action, closing: closeMore)
                gtk_box_append(moreList.of(GtkBox.self), button.widget)
                return button
            }
        }
        if !next.overflow.isEmpty { gtk_box_append((search?.after ?? end).of(GtkBox.self), more) }
        standSearch()
    }

    /// Holds `said` as the bar's search, its row across the bar; the one it held keeps standing as it does.
    private func hold(_ said: (field: GTKView, place: Int, collapses: Bool)?) {
        if let search {
            for run in [search.leading, search.before, search.after] {
                while let child = gtk_widget_get_first_child(run) { gtk_box_remove(run.of(GtkBox.self), child) }
            }
        }
        let field = said?.field as? GTKSearchFieldView
        if field !== search?.field {
            search?.field.leaves(self)
            search?.release()
            field?.stands(on: self)
            search = field.map { GTKBarSearch($0) { [weak self] in self?.standSearch() } }
            gtk_action_bar_set_center_widget(widget.opaque, search?.row)
        }
        search?.take(collapses: said?.collapses == true, saying: CoreLink().chromeWords.search)
    }

    /// Lets its field go as another bar takes the search, holding none; what it draws around it is drawn again next time.
    /// Design: docs/design/host/pages.md#a-bars-search
    func letGoOfSearch() {
        search?.release()
        search = nil
        gtk_action_bar_set_center_widget(widget.opaque, nil)
        drawsAgain = true
    }
    private var drawsAgain = false

    /// Stands the bar's search in the room a bar `width` wide leaves it.
    func fit(width: Double) {
        guard width > 0, width != self.width else { return }
        self.width = width
        standSearch()
    }

    private func standSearch() {
        guard let search, width > 0 else { return }
        search.stand(in: width) { GTKBarSearch.natural(widget) }
    }

    /// The rows of the More menu: its buttons, and the lines between its sections.
    var moreListForTesting: GTKWidget { moreList }

    /// The box holding the groups at its start, inside its band: where a test reads the color its items stand in.
    var itemsHolderForTesting: GTKWidget { start }

    /// Closes the More menu.
    private var closeMore: () -> Void {
        { [weak self] in
            if let self { gtk_menu_button_popdown(more.opaque) }
        }
    }

    /// The groups at `edge` - its start or its end - each its items' widgets, in reading order.
    func groupsForTesting(atStart: Bool) -> [[GTKWidget]] {
        var groups: [[GTKWidget]] = []
        var group = gtk_widget_get_first_child(atStart ? start : end)
        while let box = group {
            if box != more {
                var items: [GTKWidget] = []
                var item = gtk_widget_get_first_child(box)
                while let each = item {
                    items.append(each)
                    item = gtk_widget_get_next_sibling(each)
                }
                groups.append(items)
            }
            group = gtk_widget_get_next_sibling(box)
        }
        return groups
    }

    /// The action of the item whose widget is `widget` on the bar; nil for none.
    func action(on widget: GTKWidget) -> GTKToolbarAction? {
        if let label = labels.first(where: { $0.widget == widget }) { return label.action }
        let onBar = (actions.leading + actions.trailing).joined().filter { !$0.isLabel }
        guard let at = buttons.firstIndex(where: { $0.widget == widget }), at < onBar.count else { return nil }
        return onBar[at]
    }
}
