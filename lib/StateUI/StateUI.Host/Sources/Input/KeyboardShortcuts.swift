// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A window's keyboard shortcuts, read alike on every host: what states one, and the element a shortcut pressed acts
/// on - the one nearest the keyboard.
/// Design: docs/design/types/keyboard.md#in-a-window
@_spi(Host) @MainActor public enum KeyboardShortcuts {
    /// What a shortcut acts on: a button, a toggle, a bar's item, or an entry of a menu bar or of a button's menu -
    /// never a context menu's entry, whose shortcut the platform only shows beside it.
    public static func acts(_ element: MountedElement) -> Bool {
        switch element.type {
        case .button, .toggle, .toolbarButton, .toolbarToggle: true
        case .menuItem, .menuToggle: element.enclosing(type: .contextMenu) == nil
        default: false
        }
    }

    /// The elements under `root` stating `shortcut` that it acts on, standing in sight, in reading order.
    public static func stating(_ shortcut: KeyboardShortcut, under root: MountedElement) -> [MountedElement] {
        actors(under: root).filter { $0.keyboardShortcut == shortcut }
    }

    /// The element under `root` a pressed `shortcut` acts on: of those stating it in sight, the ones nearest the
    /// element holding the keyboard (`focused`), and of them the first in reading order, enabled - none where the
    /// nearest are all disabled; with nothing holding the keyboard, the first stating it, enabled. Two as near are
    /// said, as which of them acts is then not the application's choice.
    /// Design: docs/design/types/keyboard.md#in-a-window
    public static func target(
        of shortcut: KeyboardShortcut, under root: MountedElement, focused: MountedElement? = nil
    ) -> MountedElement? {
        let nearest = nearest(stating(shortcut, under: root), to: focused)
        if nearest.count > 1 {
            Complaints.say(
                "The keyboard shortcut \(shortcut) is stated twice as near the keyboard in one window: the first acts.")
        }
        return nearest.first { $0.isEffectivelyEnabled }
    }

    /// Of `stating`, those nearest `focused`: the fewest steps up from it to a holder they stand in; all of them
    /// with nothing holding the keyboard.
    private static func nearest(_ stating: [MountedElement], to focused: MountedElement?) -> [MountedElement] {
        guard let focused, stating.count > 1 else { return stating }
        var steps: [ObjectIdentifier: Int] = [:]
        var each: MountedElement? = focused
        while let holder = each {
            steps[ObjectIdentifier(holder)] = steps.count
            each = holder.parent
        }
        let distances = stating.map { element in
            sequence(first: element, next: \.parent).lazy.compactMap { steps[ObjectIdentifier($0)] }.first ?? .max
        }
        let least = distances.min() ?? .max
        return zip(stating, distances).filter { $0.1 == least }.map(\.0)
    }

    /// Whether `shortcut` gives way to what the field holding the keyboard does (`typing`): held with neither the
    /// platform's own key nor Alt - alone, or with Shift - a character key, Space, Delete or Return goes to the field, for a
    /// character or the end of what was typed, and every key is an input method's while it composes words; not a shortcut there.
    public static func givesWay(_ shortcut: KeyboardShortcut, to typing: Typing) -> Bool {
        guard shortcut.modifiers.isDisjoint(with: [.primary, .alt]) else { return false }
        switch typing {
        case .none: return false
        case .words:
            return shortcut.key.character != nil || shortcut.key.named == .space
                || shortcut.key.named == .return || shortcut.key.named == .delete
        case .composing: return true
        }
    }

    /// The shortcut a button presses on: the one it states, else its role's - Return for its window's main action,
    /// Escape for the way out.
    public static func pressing(stated: KeyboardShortcut?, role: ButtonRole?) -> KeyboardShortcut? {
        if let stated { return stated }
        switch role {
        case .primary: return KeyboardShortcut(.return, modifiers: [])
        case .cancel: return KeyboardShortcut(.escape, modifiers: [])
        case .normal, .destructive, nil: return nil
        }
    }

    /// Every shortcut the elements in sight under `root` state, once each, in reading order - those giving way to
    /// what the field holding the keyboard does left out (`typing`): what a window offers a toolkit holding its
    /// shortcuts on the window rather than on each control.
    public static func stated(under root: MountedElement, typing: Typing = .none) -> [KeyboardShortcut] {
        var found: [KeyboardShortcut] = []
        for shortcut in actors(under: root).compactMap(\.keyboardShortcut) where !found.contains(shortcut) {
            if givesWay(shortcut, to: typing) { continue }
            found.append(shortcut)
        }
        return found
    }

    /// Whether `element` is an entry of a button's menu - a `Menu` standing in content, or a button's own `.menu` -
    /// rather than a menu bar's or a context menu's: what a toolkit holding no shortcut there leaves to the window.
    public static func isButtonMenuEntry(_ element: MountedElement) -> Bool {
        [.menuItem, .menuToggle].contains(element.type)
            && element.enclosing(type: .menuBar) == nil && element.enclosing(type: .contextMenu) == nil
    }

    /// Every shortcut the entries of a menu bar under `root` state and nothing else in sight does, once each: what a
    /// toolkit whose menu bar holds its entries' shortcuts itself keeps off the window. One a view states too stays the
    /// window's, which hands it to the element nearest the keyboard.
    /// Design: docs/design/types/keyboard.md#in-a-window
    public static func onMenuBar(under root: MountedElement) -> Set<KeyboardShortcut> {
        let found = actors(under: root)
        let onBar = found.filter { $0.enclosing(type: .menuBar) != nil }.compactMap(\.keyboardShortcut)
        let elsewhere = found.filter { $0.enclosing(type: .menuBar) == nil }.compactMap(\.keyboardShortcut)
        return Set(onBar).subtracting(elsewhere)
    }

    /// A pressed `shortcut` reaching the element under `root` it acts on (`act(on:in:)`), nearest the element holding
    /// the keyboard (`focused`) - unless it gives way to what that field does (`typing`). Whether one took it.
    @discardableResult
    public static func press(
        _ shortcut: KeyboardShortcut, under root: MountedElement, in runtime: HostRuntime, typing: Typing = .none,
        focused: MountedElement? = nil
    ) -> Bool {
        if givesWay(shortcut, to: typing) { return false }
        guard let target = target(of: shortcut, under: root, focused: focused) else { return false }
        act(on: target, in: runtime)
        return true
    }

    /// Whether the list holding the keyboard (`focused`) takes the bare key of `shortcut` itself (`ItemHolders.takes`)
    /// before any shortcut does - where the platform hands a key to the view holding the keyboard first: GTK, WinUI,
    /// the page; AppKit offers the window's key equivalents first.
    /// Design: docs/design/types/keyboard.md#in-a-window
    public static func listTakes(_ shortcut: KeyboardShortcut, focused: MountedElement?) -> Bool {
        guard shortcut.modifiers.isEmpty, let focused, focused.type == .itemsView, focused.acceptsAction,
              let list = focused.cells else { return false }
        return list.takes(shortcut.key)
    }

    /// A pressed `shortcut` more than one element in sight under `root` states, where a toolkit holds each element's
    /// own: sent to the one nearest the keyboard (`press`), and spent even where that one is disabled, so the toolkit
    /// hands it to no other. False for one stated once, and for a key giving way to what the field holding the
    /// keyboard does (`typing`) - the toolkit's.
    public static func pressStatedTwice(
        _ shortcut: KeyboardShortcut, under root: MountedElement, in runtime: HostRuntime, typing: Typing = .none,
        focused: MountedElement?
    ) -> Bool {
        if givesWay(shortcut, to: typing) { return false }
        // A toolkit holds the shortcut of an element in a panel shut to nothing too, and would act on it.
        guard stating(shortcut, under: root).count > 1 || isStatedInAShutPanel(shortcut, under: root) else { return false }
        if let target = target(of: shortcut, under: root, focused: focused) { act(on: target, in: runtime) }
        return true
    }

    /// What a shortcut does to `target`, the element it reached: a button clicked, a toggle turned by its own control
    /// as the user's click turns it (`RuntimeToolkit.turn`), a bar's item or a menu's entry chosen
    /// (`MountedElement.chosen`).
    public static func act(on target: MountedElement, in runtime: HostRuntime) {
        switch target.type {
        case .button: target.send(.clicked, [], in: runtime)
        case .toggle: runtime.toolkit?.turn(target)
        default: target.chosen(in: runtime)
        }
    }

    private static func isStatedInAShutPanel(_ shortcut: KeyboardShortcut, under element: MountedElement) -> Bool {
        guard element.lifecycle == .active else { return false }
        if acts(element), element.keyboardShortcut == shortcut, element.standsInAShutPanel { return true }
        return element.held.contains { isStatedInAShutPanel(shortcut, under: $0) }
    }

    private static func actors(under root: MountedElement) -> [MountedElement] {
        var found: [MountedElement] = []
        // A menu bar's entry another of its id stands in place of states no shortcut: only one of them shows. Each
        // window's menus compose once a walk.
        var shown: [ObjectIdentifier: Set<ObjectIdentifier>] = [:]
        func stands(_ element: MountedElement) -> Bool {
            guard element.enclosing(type: .menuBar) != nil, let window = element.enclosing(type: .window) else { return true }
            if shown[ObjectIdentifier(window)] == nil { shown[ObjectIdentifier(window)] = window.inShownMenus }
            return shown[ObjectIdentifier(window)]?.contains(ObjectIdentifier(element)) == true
        }
        // A bar's item is in sight where its group is on a bar the user meets, whichever page declared it.
        var bars: [ObjectIdentifier: Set<ObjectIdentifier>] = [:]
        func isInSight(_ element: MountedElement) -> Bool {
            guard let group = element.enclosing(type: .toolbarGroup), !group.standsInAToolbar,
                  let window = element.enclosing(type: .window) else { return element.standsInSight }
            if bars[ObjectIdentifier(window)] == nil { bars[ObjectIdentifier(window)] = window.groupsOnShownBars }
            return element.standsShown && bars[ObjectIdentifier(window)]?.contains(ObjectIdentifier(group)) == true
        }
        func walk(_ element: MountedElement) {
            // A view that left states no shortcut, nor does anything under it.
            guard element.lifecycle == .active else { return }
            if acts(element), element.keyboardShortcut != nil, isInSight(element), stands(element) {
                found.append(element)
            }
            // An arrangement's slots too - its bars and menus, which its chrome shows.
            element.held.forEach(walk)
        }
        walk(root)
        return found
    }
}

@_spi(Host) extension MountedElement {
    /// The shortcut this element presses on: the one it states, else its role's (`KeyboardShortcuts.pressing`);
    /// nil for none.
    public var keyboardShortcut: KeyboardShortcut? {
        KeyboardShortcuts.pressing(
            stated: value(.keyboardShortcut).flatMap(KeyboardShortcut.init(memberValue:)),
            role: value(ButtonContract.role.token).flatMap(ButtonRole.init(memberValue:)))
    }

    /// Whether the element stands where the user meets it: it and everything holding it shown, on the page each
    /// arrangement around it shows (`shows`) - a stack's top, the selected tab, a sidebar view's sidebar while it shows -
    /// under no sheet shown after its own.
    public var standsInSight: Bool { standsInSight(shutPanelsAside: false) }

    /// Whether it does - or would, were every panel of a split open.
    private func standsInSight(shutPanelsAside: Bool) -> Bool {
        guard standsShown else { return false }
        var child = self
        while let parent = child.standsOn {
            // An overlay stands where a window lays it, and a popover goes with the view presenting it, an anchor's beside it.
            if child.type == .overlay, !ShownWindow.shows(child) { return false }
            if child.type == .popover, child.presenter?.standsShown == false { return false }
            // A sheet stands over its window wherever the view presenting it stands: the top one is in sight.
            if parent.type == .sheet {
                guard let window = parent.enclosing(type: .window) else { return false }
                return tree?.presentedSheets(in: window).last === child.placed
            }
            guard parent.standsShown, shutPanelsAside || parent.splitPresentation?.shuts(child.id) != true else { return false }
            // A slot of an arrangement - a bar, a menu - stands with the arrangement, whichever page it shows.
            if parent.slots.contains(where: { $0 === child }) {
                child = parent
                continue
            }
            guard parent.shows(child) else { return false }
            child = parent
        }
        // Under the window's sheets, none in sight.
        guard let window = enclosing(type: .window) else { return true }
        return tree?.presentedSheets(in: window).isEmpty != false
    }

    /// Whether a split's panel shut to nothing is all that keeps this element out of sight - no sheet over it, no other page.
    var standsInAShutPanel: Bool { !standsInSight && standsInSight(shutPanelsAside: true) }

    /// What this element comes and goes with: its parent, but for an overlay, which stands over the page, the sheet or the window
    /// whatever view on it declared the overlay.
    /// Design: docs/design/host/pages.md#the-overlays-of-a-window
    var standsOn: MountedElement? {
        guard type == .overlay else { return parent }
        var each = parent
        while let view = each, !NodeType.pageTypes.contains(view.type), view.type != .window, view.type != .sheet {
            each = view.parent
        }
        return each
    }
}
