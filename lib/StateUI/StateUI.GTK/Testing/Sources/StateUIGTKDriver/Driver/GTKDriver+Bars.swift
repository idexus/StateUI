// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@_spi(Host) import StateUIConformance

/// What the GTK driver reads of a page's header bar, and does on it: the groups of actions at each edge and the
/// overflow, an action chosen and what its button shows, the bar's colors and the line under its title - each from
/// the header bar GTK shows.
/// Design: docs/design/host/conformance.md#the-driver
extension GTKDriver {
    /// The bar `page` shows: each edge's groups as their boxes hold them, then the overflow's menu.
    func bar(of page: MountedElement, at edge: ToolbarEdge) throws -> String {
        let bars = try bars(of: page)
        guard edge == .top else { return said(bars.bottomToolbar) }
        guard bars.chrome.showsBar else { return BarTranscript.said(leading: [], trailing: [], overflow: []) }
        let word = { (button: GTKWidget) -> String? in
            guard let item = bars.action(on: button)?.item else { return nil }
            return BarTranscript.word(item, enabled: gtk_widget_get_sensitive(button) != 0)
        }
        let groups = { (edge: GTKWidget) in
            GTKTestHost.children(of: edge).map { GTKTestHost.children(of: $0).compactMap(word) }.filter { !$0.isEmpty }
        }
        let overflow = zip(bars.overflowButtons, bars.chrome.overflow.joined()).compactMap { button, action in
            action.item.map { BarTranscript.word($0, enabled: gtk_widget_get_sensitive(button.widget) != 0) }
        }
        return BarTranscript.said(
            leading: groups(bars.leadingGroups), trailing: groups(bars.trailingGroups), overflow: overflow)
    }

    /// The bar a toolbar standing in content shows: its own, read as a page's foot is.
    func toolbar(_ toolbar: MountedElement) throws -> String {
        guard let view = (toolbar.native as? GTKElement)?.view as? GTKToolbarView else {
            throw DriverCannot("read the bar \(toolbar.type.name) shows")
        }
        return said(view.bar)
    }

    /// Every bar of the foot's class the window shows: each page's at its foot, and each toolbar's standing in
    /// content.
    func bottomToolbars() -> [GTKBottomToolbar] {
        pageBars().compactMap(\.bottomToolbar) + (runtime?.views(GTKToolbarView.self) ?? []).map(\.bar)
    }

    /// What `foot` shows: each edge's groups as their boxes hold them, then its More's menu; nothing while it shows
    /// none.
    private func said(_ foot: GTKBottomToolbar?) -> String {
        guard let foot, gtk_widget_get_visible(foot.widget) != 0 else {
            return BarTranscript.said(leading: [], trailing: [], overflow: [])
        }
        let groups = { (atStart: Bool) in
            foot.groupsForTesting(atStart: atStart).map { group in
                group.compactMap { widget in
                    foot.action(on: widget)?.item.map { BarTranscript.word($0, enabled: gtk_widget_get_sensitive(widget) != 0) }
                }
            }.filter { !$0.isEmpty }
        }
        let overflow = zip(foot.overflowButtons, foot.actions.overflow.joined()).compactMap { button, action in
            action.item.map { BarTranscript.word($0, enabled: gtk_widget_get_sensitive(button.widget) != 0) }
        }
        return BarTranscript.said(leading: groups(true), trailing: groups(false), overflow: overflow)
    }

    /// What the words on a bar standing for the toolbar's label `element` show: its words, and its picture; nil where
    /// no bar shows it.
    func labelHolds(_ property: PropertyKey, _ element: MountedElement) -> MemberValue? {
        let labels = pageBars().flatMap(\.labels) + bottomToolbars().flatMap(\.labels)
        guard let label = labels.first(where: { $0.action.item === element }) else { return nil }
        switch property {
        case .text: return String(cString: gtk_label_get_text(label.words.opaque)).memberValue
        case .icon:
            guard let image = label.picture, let icon = gtk_image_get_gicon(image.opaque),
                  g_type_check_instance_is_a(UnsafeMutablePointer<GTypeInstance>(icon), g_file_icon_get_type()) != 0,
                  let file = g_file_icon_get_file(icon), let name = g_file_get_basename(file)
            else { return nil }
            defer { g_free(name) }
            let shown = String(cString: name)
            let named = element.value(.icon)?.string ?? ""
            return .string(PictureArithmetic.files(for: named).contains(shown) ? named : shown)
        default: return nil
        }
    }

    /// Chooses the toolbar item `element` as the user does: its button clicked, on the bar or in the overflow's menu -
    /// which GTK lets reach no button that cannot be chosen.
    func chooseAction(_ element: MountedElement) throws {
        guard let button = try actionButton(of: element) else { throw DriverCannot(.activate, on: element) }
        if gtk_widget_is_sensitive(button.widget) != 0 { button.click() }
    }

    /// What the button of the toolbar item `element` shows: its words, whether it can be chosen, where it stands,
    /// and whether its words stand beside its picture.
    func actionHolds(_ property: PropertyKey, _ element: MountedElement) throws -> MemberValue? {
        guard let button = try actionButton(of: element) else { return nil }
        let child = button.child
        switch property {
        case .text:
            let label = child.flatMap { child in
                ([child] + GTKTestHost.descendants(of: child)).first { GTKTestHost.holds($0, gtk_label_get_type()) }
            }
            if let label { return String(cString: gtk_label_get_text(label.opaque)).memberValue }
            return gtk_widget_get_tooltip_text(button.widget).map { String(cString: $0).memberValue }
        case .isEnabled: return (gtk_widget_get_sensitive(button.widget) != 0).memberValue
        case .showsMenuArrow: return button.showsArrow.memberValue
        case .isOn:
            guard GTKTestHost.holds(button.widget, gtk_toggle_button_get_type()) else { return nil }
            return (gtk_toggle_button_get_active(button.widget.of(GtkToggleButton.self)) != 0).memberValue
        case .keyboardShortcut: return element.value(.keyboardShortcut)
        case ActionElementContract.role.token:
            let destructive = gtk_widget_has_css_class(button.widget, "destructive-action") != 0
            return (destructive ? ActionRole.destructive : .normal).memberValue
        case .icon:
            // The file its image shows, standing for the name the tree gave where it is one of that name's files.
            guard let shown = child.flatMap(Self.shownFile(under:)) else { return nil }
            // Its icon, or a setting's off picture.
            let names = [element.value(.icon), element.value(.offIcon)].compactMap { $0?.string }
            return .string(names.first { PictureArithmetic.files(for: $0).contains(shown) } ?? shown)
        case .shows:
            let shown = child.map { [$0] + GTKTestHost.descendants(of: $0) } ?? []
            let picture = shown.contains { GTKTestHost.holds($0, gtk_image_get_type()) }
            let words = shown.contains { GTKTestHost.holds($0, gtk_label_get_type()) }
            return TextAndIconReading.said(text: words, icon: picture)
        default: throw DriverCannot(reading: property, of: element)
        }
    }

    /// The name of the file the first image at or under `widget` shows; nil where it shows none from a file.
    static func shownFile(under widget: GTKWidget) -> String? {
        guard let image = ([widget] + GTKTestHost.descendants(of: widget)).first(where: { GTKTestHost.holds($0, gtk_image_get_type()) }),
              let icon = gtk_image_get_gicon(image.opaque),
              g_type_check_instance_is_a(UnsafeMutablePointer<GTypeInstance>(icon), g_file_icon_get_type()) != 0,
              let file = g_file_icon_get_file(icon), let name = g_file_get_basename(file)
        else { return nil }
        defer { g_free(name) }
        return String(cString: name)
    }

    /// What the header bar of the page `element` shows: its color, the color of what stands on it, and the line
    /// under its title.
    func barHolds(_ property: PropertyKey, _ element: MountedElement) throws -> MemberValue? {
        if let toolbar = (element.native as? GTKElement)?.view as? GTKToolbarView {
            return try toolbarHolds(property, toolbar, element)
        }
        guard let page = element.type == .page ? element : element.visiblePage else {
            throw DriverCannot(reading: property, of: element)
        }
        let bars = try bars(of: page)
        runtime?.layOut()
        switch property {
        case .barBackground:
            // What the header's class paints - a color, a blur's stand-in among them, whose pixels mix with what lies
            // under it, read as the blur it stands in for, as GNOME blurs nothing inside a window; or a gradient.
            return Self.barPaint(
                of: bars.header, width: Double(gtk_widget_get_width(bars.header)),
                height: Double(gtk_widget_get_height(bars.header)))?.memberValue
        case .barForegroundColor:
            return Self.color(of: bars.header).memberValue
        default: throw DriverCannot(reading: property, of: element)
        }
    }

    /// What a toolbar standing in content shows of a bar's look: the ground its class paints over the place its
    /// layout gave it, and the color its items stand in - read where they stand, inside its band.
    private func toolbarHolds(
        _ property: PropertyKey, _ toolbar: GTKToolbarView, _ element: MountedElement
    ) throws -> MemberValue? {
        runtime?.layOut()
        switch property {
        case .barBackground:
            return Self.barPaint(
                of: toolbar.bar.widget, width: toolbar.placed?.width ?? 0, height: toolbar.placed?.height ?? 0)?
                .memberValue
        case .barForegroundColor:
            return Self.color(of: toolbar.bar.itemsHolderForTesting).memberValue
        default: throw DriverCannot(reading: property, of: element)
        }
    }

    /// The button of the toolbar item `element`, on the bar or in the overflow's menu; nil where no bar shows it.
    func actionButton(of element: MountedElement) throws -> GTKButtonView? {
        for foot in bottomToolbars() {
            let onBar = (foot.actions.leading + foot.actions.trailing).joined().filter { !$0.isLabel }
            if let at = onBar.firstIndex(where: { $0.item === element }), at < foot.buttons.count {
                return foot.buttons[at]
            }
            if let at = Array(foot.actions.overflow.joined()).firstIndex(where: { $0.item === element }),
               at < foot.overflowButtons.count {
                return foot.overflowButtons[at]
            }
        }
        for bars in pageBars() {
            let onBar = (bars.chrome.leading + bars.chrome.trailing).flatMap { $0 }.filter { !$0.isLabel }
            if let at = onBar.firstIndex(where: { $0.item === element }), at < bars.buttons.count {
                return bars.buttons[at]
            }
            if let at = Array(bars.chrome.overflow.joined()).firstIndex(where: { $0.item === element }),
               at < bars.overflowButtons.count {
                return bars.overflowButtons[at]
            }
        }
        return nil
    }

    /// The frame whose header bar stands over `page`: the innermost holding its view.
    func bars(of page: MountedElement) throws -> GTKPageBars {
        guard let view = (page.native as? GTKElement)?.view else { throw DriverCannot("read the bar of \(page.type.name)") }
        let holding = pageBars().filter { $0.page === view || gtk_widget_is_ancestor(view.widget, $0.widget) != 0 }
        guard let innermost = holding.first(where: { bars in
            !holding.contains { $0 !== bars && gtk_widget_is_ancestor($0.widget, bars.widget) != 0 }
        }) else { throw DriverCannot("read the bar of \(page.type.name)") }
        return innermost
    }

    /// Every page's frame the window shows: a page by itself, a stack's pages, a sidebar view's panes, a sheet's page.
    func pageBars() -> [GTKPageBars] {
        guard let runtime else { return [] }
        return (runtime.window?.pageBars.map { [$0] } ?? []) + runtime.views(GTKNavigationStackView.self).flatMap(\.pageBars)
            + runtime.views(GTKSidebarView.self).flatMap { [$0.sidebarBars, $0.detailBars].compactMap { $0 } }
            + runtime.windows.flatMap { $0.sheets.compactMap(\.sheet.frame) }
    }
}

extension GTKPageBars {
    /// The action whose button on the bar is `button`.
    fileprivate func action(on button: GTKWidget) -> GTKToolbarAction? {
        if let label = labels.first(where: { $0.widget == button }) { return label.action }
        let onBar = (chrome.leading + chrome.trailing).flatMap { $0 }.filter { !$0.isLabel }
        guard let at = buttons.firstIndex(where: { $0.widget == button }), at < onBar.count else { return nil }
        return onBar[at]
    }
}
