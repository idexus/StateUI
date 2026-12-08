// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A menu's entry, or a bar's item, the user chose: carried alike on every host.
/// Design: docs/design/host/pages.md#a-checked-entry
@_spi(Host) extension MountedElement {
    /// The way choosing this entry turns it - a setting's, a menu's or a bar's, the other way from how it stands; nil
    /// for an entry that acts, which choosing clicks.
    public var turnsWhenChosen: Bool? {
        guard type == .menuToggle || type == .toolbarToggle else { return nil }
        return value(.isOn)?.bool != true
    }

    /// The picture this item shows - on its bar, in a menu, behind an overflow: a setting's `off:` picture while it
    /// stands off, else its icon.
    public var itemPicture: HostPicture? {
        HostPicture(MenuEntry.picture(of: self))
    }

    /// Whether this is a setting standing on with one picture both ways, so its host marks it on itself; two pictures
    /// say it by the picture.
    public var standsOutAsOn: Bool {
        turnsWhenChosen == false && value(.offIcon) == nil
    }

    /// Whether this entry stands in a menu its window shows: one of a menu bar's while a page the window shows - its
    /// arrangement's, its sidebar's, a sheet's - composes it, an entry of its id declared further in standing in its
    /// place though it stays mounted; any other entry always. A choice of one standing in none - its click held or
    /// queued from before, its shortcut - does nothing.
    /// Design: docs/design/host/pages.md#the-menus-of-a-path
    var standsInAShownMenu: Bool {
        guard enclosing(type: .menuBar) != nil, let window = enclosing(type: .window) else { return true }
        let arrangements = [window.arrangedChildren.first { NodeType.pageTypes.contains($0.type) }]
            + (window.tree?.presentedSheets(in: window) ?? []).map(Optional.some)
        let pages = arrangements.compactMap { $0 }.flatMap { [$0.visiblePage, $0.sidebarPage] }.compactMap { $0 }
        return pages.contains { page in page.chromeMenus.menus.contains { $0.shows(self) } }
    }

    /// The user chose a row of this picker's group in a menu: its option is selected - onto its state, then its
    /// `selectedIndexChanged` - unless the row was shown from options that have since moved, no option stands at it,
    /// the picker cannot be chosen from or has left, or the option is the one selected already.
    /// Design: docs/design/host/pages.md#a-picker-in-a-menu
    public func chosen(_ row: MenuOption, in runtime: HostRuntime) {
        guard standsInAShownMenu, isEffectivelyEnabled, row.version == value(.optionsVersion)?.int ?? 0,
              (0..<(value(.options)?.strings?.count ?? 0)).contains(row.index),
              row.index != value(.selectedIndex)?.int ?? -1 else { return }
        runtime.performUserTransaction {
            reportUserChange(.selectedIndex, .selectedIndexChanged, row.index.memberValue, in: runtime)
        }
    }

    /// The user chose this entry: a setting's turns the other way - onto its state, then its `toggled` - and one that
    /// acts is clicked.
    public func chosen(in runtime: HostRuntime) {
        guard standsInAShownMenu else { return }
        // One choice of the user's: what it moves renders together.
        runtime.performUserTransaction {
            if let turned = turnsWhenChosen {
                reportUserChange(.isOn, .toggled, .bool(turned), in: runtime)
            } else {
                send(.clicked, [], in: runtime)
            }
        }
    }
}
