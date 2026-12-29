// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// A page as GNOME's applications stand one: an `AdwToolbarView` whose top bar is the page's own `AdwHeaderBar` -
/// and a tabbed view's tabs in a bar beneath it - over the page's view. In a navigation view the bars slide with
/// their page, header bar and all.
/// Design: docs/design/platforms/gtk/pages.md#a-page-and-its-header-bar
@MainActor
final class GTKPageBars: SearchHolding {
    /// The toolbar view, held until the frame goes.
    let widget: GTKWidget

    /// The page's view, which the toolbar view shows under its bar.
    let page: GTKView

    /// What the header bar shows now.
    private(set) var chrome = GTKPageChrome()

    let header: GTKWidget
    private let heading: GTKWidget
    /// The widget showing the page's title on the header bar - what a test reads.
    var titleWidget: GTKWidget { heading }

    /// The bar's start - the sidebar's toggle, then the leading groups - and its end - the trailing groups, the
    /// overflow's menu, then the main menu.
    private let startBox: GTKWidget
    let endBox: GTKWidget

    /// The groups of actions at each edge, a box each.
    let leadingGroups: GTKWidget
    let trailingGroups: GTKWidget

    /// The actions' buttons on the bar, in reading order: the leading groups', then the trailing groups'.
    private(set) var buttons: [GTKButtonView] = []

    /// The words on the bar (`ToolbarLabel`), in reading order.
    private(set) var labels: [GTKBarLabel] = []
    private var sidebarButton: GTKButtonView?

    /// The groups of actions in reading order - the leading, then the trailing - each a box on the bar; how many of
    /// them stand there, the first, the rest behind More; and the bar's width they were last stood for.
    /// Design: docs/design/platforms/gtk/pages.md#a-bar-with-no-room
    private var groups: [(box: GTKWidget, actions: [GTKToolbarAction])] = []
    private var standing = 0
    private var fittedWidth: Int32?

    /// The actions placed behind More whatever the room, and the bar's More: hidden while nothing stands behind it.
    private var placed: [[GTKToolbarAction]] = []
    private let overflowButton: GTKWidget
    private let overflowList: GTKWidget

    /// The bar's main menu - GNOME's in place of a menu bar - and the menus it holds; nil while the page declares none.
    private(set) var mainMenu: (button: GTKWidget, menu: GTKMenu)?
    fileprivate var overflowPopover: GTKWidget?

    /// The bar beneath the header bar holding a tabbed view's switcher, where the page has one.
    private var tabsBar: GTKWidget?

    /// The page's search: the search bar beneath the header bar holding its field, and the toggle revealing it.
    private typealias HeaderSearch = (bar: GTKWidget, toggle: GTKWidget, close: GTKButtonView)
    private var searching: HeaderSearch?

    /// The row in the tabs' bar the switcher stands in.
    private var tabsRow: GTKWidget?

    /// The style sheet's class painting the header bar, and the tabs' bar with it.
    private var barClass: String?
    private var edgeScale: Int32?

    /// Whether the bar's gradient was painted before the header bar had a size, to be painted again once it has.
    private var paintsAgainWhenSized = false
    private(set) var overflowButtons: [GTKButtonView] = []

    init(page: GTKView) {
        self.page = page
        widget = adw_toolbar_view_new()!
        g_object_ref_sink(widget)
        header = adw_header_bar_new()!
        // The title stands at the bar's start, after the way back and the sidebar's toggle, before the leading
        // actions. Keep the middle empty.
        // Design: docs/design/platforms/gtk/pages.md#the-chrome
        heading = adw_window_title_new("", nil)!
        adw_header_bar_set_title_widget(header.opaque, gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 0))
        startBox = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 6)!
        leadingGroups = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, Self.groupSpacing)!
        gtk_box_append(startBox.of(GtkBox.self), heading)
        gtk_box_append(startBox.of(GtkBox.self), leadingGroups)
        adw_header_bar_pack_start(header.opaque, startBox)
        endBox = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 6)!
        trailingGroups = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, Self.groupSpacing)!
        gtk_box_append(endBox.of(GtkBox.self), trailingGroups)
        overflowList = gtk_box_new(GTK_ORIENTATION_VERTICAL, 0)!
        let popover = gtk_popover_new()!
        gtk_popover_set_child(popover.of(GtkPopover.self), overflowList)
        overflowPopover = popover
        overflowButton = gtk_menu_button_new()!
        gtk_menu_button_set_icon_name(overflowButton.opaque, "view-more-symbolic")
        gtk_widget_set_tooltip_text(overflowButton, CoreLink().chromeWords.more)
        gtk_menu_button_set_popover(overflowButton.opaque, popover)
        gtk_widget_set_visible(overflowButton, 0)
        // Before the main menu, which is appended after it at the very end.
        gtk_box_append(endBox.of(GtkBox.self), overflowButton)
        adw_header_bar_pack_end(header.opaque, endBox)
        adw_toolbar_view_add_top_bar(widget.opaque, header)
        if let previous = gtk_widget_get_parent(page.widget),
           g_type_check_instance_is_a(previous.of(GTypeInstance.self), adw_toolbar_view_get_type()) != 0 {
            adw_toolbar_view_set_content(previous.opaque, nil)
        }
        adw_toolbar_view_set_content(widget.opaque, page.widget)
        Self.standingFrames.append(Standing(self))
    }

    /// Lets go of the toolbar view and nothing in it: a page popped still slides away in it, and GTK lets it go once
    /// the slide is over.
    isolated deinit {
        g_object_unref(widget)
    }

    /// What parts one group of actions from the next: twice the room between two buttons of a group.
    private static let groupSpacing: Int32 = 12

    /// Shows `chrome` on the header bar, writing only what differs from what it shows.
    func show(_ chrome: GTKPageChrome) {
        var chrome = chrome
        // A page hiding its header bar keeps the tabs beneath it: they are the way to the others.
        if !chrome.showsBar, !chrome.tabRows.isEmpty { chrome.barStandsElsewhere = true }
        if chrome.title != self.chrome.title { adw_window_title_set_title(heading.opaque, chrome.title) }
        if chrome.showsTitle != self.chrome.showsTitle {
            gtk_widget_set_visible(heading, chrome.showsTitle ? 1 : 0)
        }
        // A bar another frame shows goes, and comes back, at once with the tab's page; one the page hides slides.
        // Design: docs/design/platforms/gtk/pages.md#tabs
        if chrome.barStandsElsewhere != self.chrome.barStandsElsewhere {
            gtk_widget_set_visible(header, chrome.barStandsElsewhere ? 0 : 1)
        }
        let revealed = chrome.showsBar || chrome.barStandsElsewhere
        if revealed != (self.chrome.showsBar || self.chrome.barStandsElsewhere) {
            adw_toolbar_view_set_reveal_top_bars(widget.opaque, revealed ? 1 : 0)
        }
        if chrome.offersBack != self.chrome.offersBack {
            adw_header_bar_set_show_back_button(header.opaque, chrome.offersBack ? 1 : 0)
        }
        if chrome.offersClose != self.chrome.offersClose {
            adw_header_bar_set_show_end_title_buttons(header.opaque, chrome.offersClose ? 1 : 0)
        }
        // The tabs this frame held may stand on another tab's frame since: it takes them back.
        if !holds(chrome.tabRows) { showTabs(chrome.tabRows) }
        showFoot(chrome.foot)
        chrome.page?.bars = self
        show(chrome.page?.barEdges ?? [:])
        if chrome.barBackground != self.chrome.barBackground || chrome.barForeground != self.chrome.barForeground {
            paintBar(background: chrome.barBackground, foreground: chrome.barForeground)
        }
        showActions(leading: chrome.leading, trailing: chrome.trailing, overflow: chrome.overflow)
        if chrome.search !== self.chrome.search { showSearch(chrome.search) }
        showMainMenu(chrome.mainMenu)
        showSidebarButton(chrome.sidebar)
        self.chrome = chrome
    }

    /// Paints the header bar and what stands on it - a color or a gradient, its words in the color written, else
    /// light on a dark band and dark on a light one (`BandTextColor`) - as a class of the host's style sheet; nil keeps
    /// the platform's. A gradient is drawn for the header bar's size as it stands, again once it has one.
    /// Design: docs/design/platforms/gtk/pages.md#the-bars-look
    private func paintBar(background: MemberValue?, foreground: MemberValue?) {
        let size = (width: Double(gtk_widget_get_width(header)), height: Double(gtk_widget_get_height(header)))
        paintsAgainWhenSized = HostBrush(background).isGradient && (size.width <= 0 || size.height <= 0)
        let painted = GTKStyleSheet.bar(
            background: background, over: size,
            foreground: BandTextColor.color(on: background, written: foreground).flatMap(GTKBrush.rgba))
        for bar in [header] + (tabsBar.map { [$0] } ?? []) {
            if let barClass { gtk_widget_remove_css_class(bar, barClass) }
            if let painted { gtk_widget_add_css_class(bar, painted) }
        }
        barClass = painted
    }

    /// The tabs' switchers, one over another, in a bar of their own beneath the header bar, which scrolls them across where
    /// the page is narrower than its tabs: the header bar keeps its room for the title and the buttons.
    /// Design: docs/design/platforms/gtk/pages.md#tabs
    private func showTabs(_ tabs: [GTKView]) {
        if let tabsBar { adw_toolbar_view_remove(widget.opaque, tabsBar) }
        tabsBar = nil
        tabsRow = nil
        guard !tabs.isEmpty else { return }

        let row = gtk_box_new(GTK_ORIENTATION_VERTICAL, 6)!
        gtk_widget_add_css_class(row, "toolbar")
        // In the middle of the bar, scrolled across where it is wider.
        gtk_widget_set_halign(row, GTK_ALIGN_CENTER)
        for switcher in tabs.map(\.widget) {
            if let before = gtk_widget_get_parent(switcher),
               g_type_check_instance_is_a(before.of(GTypeInstance.self), gtk_box_get_type()) != 0 {
                gtk_box_remove(before.of(GtkBox.self), switcher)
            }
            gtk_widget_set_halign(switcher, GTK_ALIGN_CENTER)
            gtk_box_append(row.of(GtkBox.self), switcher)
        }
        let bar = gtk_scrolled_window_new()!
        gtk_scrolled_window_set_policy(bar.opaque, GTK_POLICY_AUTOMATIC, GTK_POLICY_NEVER)
        gtk_scrolled_window_set_propagate_natural_height(bar.opaque, 1)
        gtk_scrolled_window_set_child(bar.opaque, row)
        if let barClass { gtk_widget_add_css_class(bar, barClass) }
        adw_toolbar_view_add_top_bar(widget.opaque, bar)
        tabsBar = bar
        tabsRow = row
    }

    /// Whether the frame's bar holds `tabs`, all of them and in their order - none where it shows none.
    private func holds(_ tabs: [GTKView]) -> Bool {
        guard let tabsRow else { return tabs.isEmpty }
        var standing: [GTKWidget] = [], next = gtk_widget_get_first_child(tabsRow)
        while let each = next { standing.append(each); next = gtk_widget_get_next_sibling(each) }
        return !tabs.isEmpty && standing == tabs.map(\.widget)
    }

    /// The page's bar at its foot; nil until the page shows one.
    private(set) var bottomToolbar: GTKBottomToolbar?

    /// How tall the bar at the page's foot asks to stand; nothing while it shows none.
    var footHeight: Double {
        guard let foot = bottomToolbar, gtk_widget_get_visible(foot.widget) != 0 else { return 0 }
        var (least, natural): (Int32, Int32) = (0, 0)
        gtk_widget_measure(foot.widget, GTK_ORIENTATION_VERTICAL, -1, &least, &natural, nil, nil)
        return Double(natural)
    }

    /// Shows `actions` on the bar at the page's foot; none hides it.
    /// Design: docs/design/platforms/gtk/pages.md#the-bar-at-the-foot
    private func showFoot(_ actions: GTKBottomToolbarActions) {
        guard !actions.isEmpty || bottomToolbar != nil else { return }
        let foot = bottomToolbar ?? {
            let made = GTKBottomToolbar()
            adw_toolbar_view_add_bottom_bar(widget.opaque, made.widget)
            bottomToolbar = made
            return made
        }()
        // Shown before it stands its search: GTK measures a hidden bar as nothing wide.
        gtk_widget_set_visible(foot.widget, actions.isEmpty ? 0 : 1)
        foot.show(actions)
    }

    /// A flat bar follows the scroller's edge. A hard edge owns its border.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    func show(_ edges: [RoomSide: BarEdge]) {
        updateEdgeStyle()
        let style = { (side: RoomSide) in
            edges[side].map { $0.look == .hard && $0.holdsLine } == true ? ADW_TOOLBAR_RAISED_BORDER : ADW_TOOLBAR_FLAT
        }
        adw_toolbar_view_set_bottom_bar_style(widget.opaque, style(.bottom))
        adw_toolbar_view_set_top_bar_style(widget.opaque, style(.top))
    }

    private func updateEdgeStyle() {
        let contrast = adw_style_manager_get_high_contrast(adw_style_manager_get_default()) != 0
        let scale = contrast ? nil : gtk_widget_get_scale_factor(widget)
        guard scale != edgeScale else { return }
        if let edgeScale { gtk_widget_remove_css_class(widget, GTKStyleSheet.barEdges(scale: edgeScale)) }
        if let scale { gtk_widget_add_css_class(widget, GTKStyleSheet.barEdges(scale: scale)) }
        edgeScale = scale
    }

    /// The page's search, as GNOME's applications stand one: a search bar beneath the header bar holding `field`,
    /// revealed by the magnifier's toggle after the actions - the toggle pressed in while it shows, and taking input
    /// while the field does - or none for nil.
    /// Design: docs/design/platforms/gtk/pages.md#the-bars-search
    private func showSearch(_ field: GTKView?) {
        if let searching {
            gtk_search_bar_set_child(searching.bar.opaque, nil)
            adw_toolbar_view_remove(widget.opaque, searching.bar)
            gtk_box_remove(endBox.of(GtkBox.self), searching.toggle)
            self.searching = nil
            (chrome.search as? GTKSearchFieldView)?.leaves(self)
        }
        guard let field = field as? GTKSearchFieldView else { return }
        field.stands(on: self)
        let made = Self.searching(field)
        adw_toolbar_view_add_top_bar(widget.opaque, made.bar)
        gtk_box_insert_child_after(endBox.of(GtkBox.self), made.toggle, trailingGroups)
        searching = made
        showQuery(in: field)
    }

    /// Lets its field go as another bar takes the search, holding none; what it draws around it is drawn again next time.
    /// Design: docs/design/host/pages.md#a-bars-search
    func letGoOfSearch() {
        showSearch(nil)
        chrome.search = nil
    }

    func searchTurned() {
        if let field = chrome.search as? GTKSearchFieldView { showQuery(in: field) }
    }

    private func showQuery(in field: GTKSearchFieldView) {
        guard let searching, !field.holdsKeyboard else { return }
        let show = !field.text.isEmpty
        let visible = gtk_search_bar_get_search_mode(searching.bar.opaque) != 0
        guard visible != show else { return }
        let root = gtk_widget_get_root(field.widget)
        let before = root.flatMap { gtk_root_get_focus($0) }
        gtk_search_bar_set_search_mode(searching.bar.opaque, show ? 1 : 0)
        if let root, field.holdsKeyboard { gtk_root_set_focus(root, before) }
    }

    func isSearchToggle(_ target: GTKWidget) -> Bool {
        guard let toggle = searching?.toggle else { return false }
        return target == toggle || gtk_widget_is_ancestor(target, toggle) != 0
    }

    func closeBarSearch() {
        if let searching { gtk_search_bar_set_search_mode(searching.bar.opaque, 0) }
    }

    /// GNOME's search on a bar: a search bar holding `field`, and the magnifier's toggle revealing it.
    private static func searching(_ field: GTKSearchFieldView) -> HeaderSearch {
        let bar = gtk_search_bar_new()!
        let row = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 6)!
        let close = field.makeCloseButton()
        gtk_widget_set_halign(row, GTK_ALIGN_CENTER)
        gtk_box_append(row.of(GtkBox.self), field.widget)
        gtk_box_append(row.of(GtkBox.self), close.widget)
        gtk_search_bar_set_child(bar.opaque, row)
        gtk_search_bar_connect_entry(bar.opaque, field.widget.opaque)
        let toggle = gtk_toggle_button_new()!
        gtk_button_set_icon_name(toggle.of(GtkButton.self), "system-search-symbolic")
        gtk_widget_set_tooltip_text(toggle, CoreLink().chromeWords.search)
        g_object_bind_property(
            UnsafeMutableRawPointer(toggle), "active", UnsafeMutableRawPointer(bar), "search-mode-enabled",
            GBindingFlags(rawValue: STATEUI_BINDING_BIDIRECTIONAL.rawValue | STATEUI_BINDING_SYNC_CREATE.rawValue))
        g_object_bind_property(
            UnsafeMutableRawPointer(field.widget), "sensitive", UnsafeMutableRawPointer(toggle), "sensitive",
            STATEUI_BINDING_SYNC_CREATE)
        return (bar, toggle, close)
    }

    /// The sidebar's toggle at the bar's start, pressed in while the sidebar shows, while the page offers it.
    private func showSidebarButton(_ sidebar: (shows: Bool, toggle: () -> Void)?) {
        guard let sidebar else {
            if let sidebarButton { gtk_box_remove(startBox.of(GtkBox.self), sidebarButton.widget) }
            sidebarButton = nil
            return
        }
        if sidebarButton == nil {
            let button = GTKButtonView(toggles: true)
            gtk_button_set_icon_name(button.widget.of(GtkButton.self), "sidebar-show-symbolic")
            gtk_widget_set_tooltip_text(button.widget, CoreLink().chromeWords.sidebar)
            gtk_box_prepend(startBox.of(GtkBox.self), button.widget)
            sidebarButton = button
        }
        sidebarButton?.onClicked = sidebar.toggle
        gtk_toggle_button_set_active(sidebarButton?.widget.of(GtkToggleButton.self), sidebar.shows ? 1 : 0)
    }

    /// The sidebar's toggle, where the bar shows one.
    var sidebarToggle: GTKButtonView? { sidebarButton }

    /// The page's search bar and the toggle revealing it, where the page has a search on its bar.
    var searchingForTesting: (bar: GTKWidget, toggle: GTKWidget)? { searching.map { ($0.bar, $0.toggle) } }

    /// The rows of the bar's More menu: its buttons, and the lines between its sections.
    var overflowListForTesting: GTKWidget { overflowList }

    /// The groups of actions as buttons at each edge, a group a box of its own (`box(of:)`), and the overflow behind a
    /// menu at the bar's end.
    /// Design: docs/design/platforms/gtk/pages.md#the-chrome
    private func showActions(
        leading: [[GTKToolbarAction]], trailing: [[GTKToolbarAction]], overflow: [[GTKToolbarAction]]
    ) {
        let drawsLike = { (new: [GTKToolbarAction], old: [GTKToolbarAction]) in
            new.count == old.count && zip(new, old).allSatisfy { $0.draws(like: $1) }
        }
        let groupsLike = { (new: [[GTKToolbarAction]], old: [[GTKToolbarAction]]) in
            new.count == old.count && zip(new, old).allSatisfy(drawsLike)
        }
        let onBar = (leading + trailing).flatMap { $0 }
        guard !groupsLike(leading, chrome.leading) || !groupsLike(trailing, chrome.trailing)
            || !groupsLike(overflow, chrome.overflow)
        else {
            for (button, action) in zip(buttons, onBar.filter { !$0.isLabel }) { button.performs(action) }
            groups = zip(groups, leading + trailing).map { (box: $0.box, actions: $1) }
            placed = overflow
            for (button, action) in zip(overflowButtons, behind.joined()) {
                button.performs(action, closing: closeOverflow)
            }
            return
        }

        for edge in [leadingGroups, trailingGroups] {
            while let group = gtk_widget_get_first_child(edge) { gtk_box_remove(edge.of(GtkBox.self), group) }
        }
        (buttons, labels) = ([], [])
        groups = []
        for (edge, edgeGroups) in [(leadingGroups, leading), (trailingGroups, trailing)] {
            for group in edgeGroups {
                let (box, joined) = Self.box(of: group, on: .top)
                for action in group {
                    // Words stand on the bar as a label; an action as its button.
                    if action.isLabel {
                        let label = GTKBarLabel(action)
                        gtk_box_append(box.of(GtkBox.self), label.widget)
                        labels.append(label)
                        continue
                    }
                    let button = GTKButtonView.action(action, joined: joined)
                    gtk_box_append(box.of(GtkBox.self), button.widget)
                    buttons.append(button)
                }
                gtk_box_append(edge.of(GtkBox.self), box)
                groups.append((box, group))
            }
        }
        placed = overflow
        standing = groups.count
        fittedWidth = nil
        showOverflow()
        fit()
    }

    /// The box a group of the bar at `edge` stands in, and whether it is joined: one its author declared, its buttons
    /// libadwaita's linked ones on one rounded ground, each lit alone under the pointer (`CapsulePlace`); a lone item's
    /// own bare.
    /// Design: docs/design/platforms/gtk/pages.md#the-chrome
    static func box(of group: [GTKToolbarAction], on edge: ToolbarEdge) -> (box: GTKWidget, joined: Bool) {
        let joined = CapsulePlace.places(count: group.count, standsAlone: group.first?.standsAlone ?? true, on: edge)
            .contains { $0 != .none }
        let box = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, joined ? 0 : 6)!
        if joined { gtk_widget_add_css_class(box, "linked") }
        return (box, joined)
    }

    /// The groups that left the bar, then those placed behind More whatever the room, each apart.
    private var behind: [[GTKToolbarAction]] {
        BarFit.groupsBehind(left: groups.dropFirst(standing).map(\.actions), placed: placed)
    }

    /// Fills the bar's More with what stands behind it, a line between one group and the next, and shows it while
    /// anything does.
    private func showOverflow() {
        while let row = gtk_widget_get_first_child(overflowList) { gtk_box_remove(overflowList.of(GtkBox.self), row) }
        overflowButtons = []
        for (index, group) in behind.enumerated() {
            if index > 0 { gtk_box_append(overflowList.of(GtkBox.self), gtk_separator_new(GTK_ORIENTATION_HORIZONTAL)) }
            for action in group {
                let button = GTKButtonView.action(action, inMenu: true)
                button.performs(action, closing: closeOverflow)
                gtk_box_append(overflowList.of(GtkBox.self), button.widget)
                overflowButtons.append(button)
            }
        }
        stand(standing)
    }

    /// Stands as many groups on the bar as fit in the width it was given, the first in reading order, the rest
    /// behind More (`BarFit`) - again only when that width or the groups changed.
    /// Design: docs/design/platforms/gtk/pages.md#a-bar-with-no-room
    func fit() {
        updateEdgeStyle()
        if paintsAgainWhenSized, gtk_widget_get_width(header) > 0 {
            paintBar(background: chrome.barBackground, foreground: chrome.barForeground)
        }
        // The bar at the foot fits its own room: a sheet's page has no header bar to measure by.
        if let foot = bottomToolbar { foot.fit(width: Double(room(of: foot.widget))) }
        let width = room(of: header)
        guard width > 0, width != fittedWidth else { return }
        fittedWidth = width
        let fitting = BarFit.standing(groups: groups.count) { trial in
            stand(trial.groups)
            var least: Int32 = 0
            var natural: Int32 = 0
            gtk_widget_measure(header, GTK_ORIENTATION_HORIZONTAL, -1, &least, &natural, nil, nil)
            return (trial.title == .centered ? natural : least) <= width
        }
        guard fitting.groups != standing else { return stand(standing) }
        standing = fitting.groups
        showOverflow()
    }

    /// The room `bar` has: its width, but no further than any widget around it reaches - a breakpoint lets the
    /// window stand narrower than the bar asks, and the bar, given what it asks, runs past the edge unseen.
    private func room(of bar: GTKWidget) -> Int32 {
        var room = gtk_widget_get_width(bar)
        var around = gtk_widget_get_parent(bar)
        while let each = around {
            var from = graphene_point_t(x: 0, y: 0)
            var to = graphene_point_t(x: 0, y: 0)
            if gtk_widget_compute_point(bar, each, &from, &to) != 0 {
                room = min(room, gtk_widget_get_width(each) - GTKPixels.distance(Double(to.x), rounding: .up))
            }
            around = gtk_widget_get_parent(each)
        }
        return room
    }

    /// The first `count` groups shown on the bar, and its More while anything stands behind it.
    private func stand(_ count: Int) {
        for (index, group) in groups.enumerated() { gtk_widget_set_visible(group.box, index < count ? 1 : 0) }
        gtk_widget_set_visible(overflowButton, count < groups.count || !placed.isEmpty ? 1 : 0)
    }

    /// Every frame standing, held weakly: a window laid out at a new size has each stand its bar again.
    private static var standingFrames: [Standing] = []

    /// Stands every frame's bar for the room it was given, after a window's layout.
    static func fitBars() {
        standingFrames.removeAll { $0.frame == nil }
        for each in standingFrames { each.frame?.fit() }
    }

    /// A frame, held weakly.
    private struct Standing {
        weak var frame: GTKPageBars?
        init(_ frame: GTKPageBars) { self.frame = frame }
    }
}

extension GTKPageBars {
    /// The menus at the bar's very end, as GNOME's applications hold theirs: a main menu holding each as a submenu.
    /// Design: docs/design/platforms/gtk/pages.md#menus
    private func showMainMenu(_ entries: [MenuEntry]) {
        let menu = entries.isEmpty ? nil : GTKMenu(entries, at: .main)
        if let mainMenu, let menu, menu.stands(like: mainMenu.menu) { return }
        if let mainMenu { gtk_box_remove(endBox.of(GtkBox.self), mainMenu.button) }
        mainMenu = nil
        guard let menu, !menu.isEmpty else { return }

        let button = gtk_menu_button_new()!
        gtk_menu_button_set_icon_name(button.opaque, "open-menu-symbolic")
        gtk_widget_set_tooltip_text(button, CoreLink().chromeWords.mainMenu)
        gtk_menu_button_set_menu_model(button.opaque, g_menu_model(menu.model))
        gtk_widget_insert_action_group(button, menu.group, OpaquePointer(menu.actions))
        gtk_box_append(endBox.of(GtkBox.self), button)
        mainMenu = (button, menu)
    }

    /// Closes the overflow's menu.
    private var closeOverflow: () -> Void {
        { [weak self] in
            if let popover = self?.overflowPopover { gtk_popover_popdown(popover.of(GtkPopover.self)) }
        }
    }
}

extension GTKButtonView {
    /// A button performing `action`: on the header bar its picture as an icon - its title beside it where it says
    /// so - else its title; in the overflow's menu its title, flat; colored where it destroys something; a setting's
    /// a toggle button, pressed in while on; one holding a menu, the button a button's menu makes - a split button
    /// raised in a `joined` group, in the overflow's menu a menu button opening what it offers there.
    /// Design: docs/design/platforms/gtk/pages.md#the-chrome
    static func action(_ action: GTKToolbarAction, inMenu: Bool = false, joined: Bool = false) -> GTKButtonView {
        // In the overflow's menu, a button offering nothing there is its own action (`ButtonMenu.inOverflow`).
        let menu = action.menu.flatMap { inMenu && $0.inOverflow == nil ? nil : $0 }
        let opening = menu.map { inMenu ? .click : $0.opening } ?? .none
        let button = GTKButtonView(toggles: action.isOn != nil, menu: opening)
        // The linked box of a joined group raises a button and a menu button; a split button says so itself.
        if joined, opening == .arrow {
            gtk_widget_add_css_class(button.widget, "raised")
            gtk_widget_add_css_class(button.widget, GTKStyleSheet.linkedSplit)
        }
        if let menu {
            button.setMenu(GTKMenu(inMenu ? menu.inOverflow ?? [] : menu.entries, at: .button))
            button.showsArrow = inMenu || menu.showsArrow
        }
        button.stands(as: action)
        let pictured = !inMenu && action.icon.map {
            button.setIcon($0, size: 16, caption: action.title, showsCaption: action.showsTitle)
        } == true
        if !pictured { button.setText(action.title) }
        button.setEnabled(action.isEnabled)
        if inMenu { gtk_widget_add_css_class(button.widget, "flat") }
        if action.isDestructive {
            gtk_widget_add_css_class(button.widget, "destructive-action")
            if inMenu { gtk_widget_add_css_class(button.widget, GTKStyleSheet.destructiveWords) }
        }
        button.performs(action)
        return button
    }

    /// Puts a setting's button as the tree says `action` stands - a click turned it over by itself, and the tree makes another
    /// as that moves.
    private func stands(as action: GTKToolbarAction) {
        guard let isOn = action.isOn else { return }
        gtk_toggle_button_set_active(widget.of(GtkToggleButton.self), isOn ? 1 : 0)
    }

    /// Has the button perform `action`. One behind a bar's More runs `close` before, and before an entry of the menu it opens
    /// acts.
    /// Design: docs/design/platforms/gtk/pages.md#the-chrome
    func performs(_ action: GTKToolbarAction, closing close: (() -> Void)? = nil) {
        onClicked = { [weak self] in
            close?()
            self?.stands(as: action)
            action.perform()
        }
        if let close { menu?.onChosen = close }
    }
}
