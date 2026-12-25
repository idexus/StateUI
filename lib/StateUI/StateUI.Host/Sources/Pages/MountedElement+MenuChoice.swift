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

    /// Whether this is a setting standing on with one picture both ways, or with none while it is on, so its host marks it
    /// on itself; two pictures say it by the picture.
    public var standsOutAsOn: Bool {
        turnsWhenChosen == false && (value(.offIcon) == nil || HostPicture(value(.icon)) == nil)
    }

    /// Whether this entry stands in a menu its window shows: one of a menu bar's while a page the window shows - its
    /// arrangement's, its sidebar's, a sheet's - composes it, an entry of its id declared further in standing in its
    /// place though it stays mounted; a page's bar's item, and what its menu holds, while a bar the window shows has it; any other
    /// entry always. A choice of one standing in none - its click held or
    /// queued from before, its shortcut - does nothing.
    /// Design: docs/design/host/pages.md#the-menus-of-a-path
    var standsInAShownMenu: Bool {
        // A toolbar standing in content may hide as its menu takes the pointer or the focus it was shown for, as a button may.
        if let group = enclosing(type: .toolbarGroup), !group.standsInAToolbar { return group.isShownThroughout }
        guard enclosing(type: .menuBar) != nil, let window = enclosing(type: .window) else { return true }
        return window.inShownMenus.contains(ObjectIdentifier(self))
    }

    /// The elements the menus this window shows hold - those of its arrangement's visible page and sidebar page, and
    /// of each sheet's - composed once.
    var inShownMenus: Set<ObjectIdentifier> {
        let arrangements = [arrangedChildren.first { NodeType.pageTypes.contains($0.type) }]
            + (tree?.presentedSheets(in: self) ?? []).map(Optional.some)
        let pages = arrangements.compactMap { $0 }.flatMap { [$0.visiblePage, $0.sidebarPage] }.compactMap { $0 }
        var held: Set<ObjectIdentifier> = []
        for page in pages { for menu in page.chromeMenus.menus { menu.collect(into: &held) } }
        return held
    }

    /// The numbers of this picker's options' values, one each in their order.
    public var optionNumbers: [Int] { value(.optionNumbers).flatMap([Int].init(memberValue:)) ?? [] }

    /// The user chose a row of this picker's group in a menu: the value it was shown for is told, where it stands now - onto
    /// its state, then its `selectedIndexChanged` - unless that value is gone, the picker cannot be chosen from, or no menu
    /// its window shows holds it. What selects nothing new - the value it holds - the picker itself refuses.
    /// Design: docs/design/host/pages.md#a-picker-in-a-menu
    public func chosen(_ row: MenuOption, in runtime: HostRuntime) {
        guard standsInAShownMenu, isEffectivelyEnabled, let place = optionNumbers.firstIndex(of: row.number) else { return }
        runtime.performUserTransaction {
            reportUserChange(.selectedIndex, .selectedIndexChanged, place.memberValue, in: runtime)
        }
    }

    /// The user chose this entry: a setting's turns the other way - onto its state, then its `toggled` - and one that
    /// acts is clicked. An open menu shows what it was opened with, so an entry put out of reach since does nothing.
    /// Design: docs/design/host/pages.md#the-menus-of-a-path
    public func chosen(in runtime: HostRuntime) {
        guard standsInAShownMenu, isEffectivelyEnabled else { return }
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
