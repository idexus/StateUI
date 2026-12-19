// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// The actions a bar shows - the window's title bar's, a sheet's head's, or a sidebar view's pane's - in reading order, each with its group's
/// place, the leading edge's first, or -1 behind "more"; drawn again only where they changed.
/// Design: docs/design/platforms/winui/pages.md#the-windows-chrome
@MainActor
struct WinUIToolbarActions {
    /// The bar the actions stand on.
    enum Bar {
        case titleBar, sheet, pane, foot
    }

    let bar: Bar

    /// The actions as they were last drawn, in reading order, those behind "more" last.
    private(set) var drawn: [WinUIToolbarAction] = []
    private var drawnPlaces: [Int32] = []

    /// Whether each action drawn stands behind "more", in the order of `drawn`.
    var drawnBehindMore: [Bool] { drawnPlaces.map { $0 < 0 } }
    private var drawnLeading: Int32 = 0

    /// Updates changed actions and their menus. Negative places group overflow entries by section.
    mutating func show(
        leading: [[WinUIToolbarAction]], trailing: [[WinUIToolbarAction]], overflow: [[WinUIToolbarAction]],
        on handle: StateUIObjectRef
    ) {
        let groups = leading + trailing
        let actions = (groups + overflow).flatMap { $0 }
        let places = groups.enumerated().flatMap { place, group in group.map { _ in Int32(place) } }
            + overflow.enumerated().flatMap { section, group in group.map { _ in Int32(-1 - section) } }
        let leadingGroups = Int32(leading.count)
        if actions.count != drawn.count || places != drawnPlaces || leadingGroups != drawnLeading
            || !zip(actions, drawn).allSatisfy({ $0.draws(like: $1) }) {
            draw(actions, places: places, leading: leadingGroups, on: handle)
            drawnPlaces = places
            drawnLeading = leadingGroups
            showMenus(of: actions, places: places, on: handle)
        }
        drawn = actions
    }

    /// Writes `actions` on the bar through the relay.
    private func draw(_ actions: [WinUIToolbarAction], places: [Int32], leading: Int32, on handle: StateUIObjectRef) {
        let set = switch bar {
        case .titleBar: stateui_winui_title_bar_set_actions
        case .sheet: stateui_winui_sheet_set_actions
        case .pane: stateui_winui_split_set_actions
        case .foot: stateui_winui_bottom_toolbar_set_actions
        }
        // Each button's place on a capsule, its group's on the bar; none behind "more".
        // Design: docs/design/platforms/winui/pages.md#a-bars-buttons
        let capsules = Dictionary(grouping: actions.indices.filter { places[$0] >= 0 }) { places[$0] }
            .reduce(into: [Int32](repeating: CapsulePlace.none.rawValue, count: actions.count)) { capsules, group in
                let indices = group.value.sorted()
                let standing = CapsulePlace.places(
                    count: indices.count, standsAlone: actions[indices[0]].standsAlone, on: bar == .foot ? .bottom : .top)
                for (index, place) in zip(indices, standing) { capsules[index] = place.rawValue }
            }
        WinUIStrings.withCStrings(actions.map(\.title)) { titles in
            WinUIStrings.withCStrings(actions.map { $0.identifier ?? "" }) { identifiers in
                // A picture the item leaves out on the bar stays its entry's behind "more".
                let icons = zip(actions, places).map { action, place in
                    WinUIStrings.lines(place < 0 || action.showsPicture ? action.icon : [])
                }
                WinUIStrings.withCStrings(icons) { icons in
                    let spelled = actions.map { $0.shortcut.flatMap(WinUIShortcuts.spelled) ?? (key: 0, modifiers: 0) }
                    set(
                        handle, titles, identifiers, icons, actions.map(\.showsWords), actions.map(\.isDestructive),
                        // Words on the bar stand as they are; behind "more", an entry nobody can choose.
                        places, leading, zip(actions, places).map { $0.isLabel ? $1 >= 0 : $0.isEnabled },
                        spelled.map(\.key), spelled.map(\.modifiers),
                        actions.map { $0.shortcut.map { KeyboardShortcuts.givesWay($0, to: .words) } ?? false },
                        actions.map { $0.isLabel ? -2 : $0.isOn.map { $0 ? 1 : 0 } ?? -1 },
                        zip(actions, places).map { action, place in action.menu?.standing(behind: place < 0) ?? 0 },
                        capsules, Int32(actions.count))
                }
            }
        }
    }

    /// Each button keeps its own menu. In overflow, a click opens the menu offered there.
    /// Design: docs/design/platforms/winui/pages.md#the-windows-chrome
    private static func menus(
        of actions: [WinUIToolbarAction], places: [Int32]
    ) -> [(place: Int32, longPress: Bool, menu: WinUIMenu)] {
        return zip(actions.indices, actions).compactMap { place, action in
            let behind = places[place] < 0
            // Behind "more", a button offering nothing there is its own action (`ButtonMenu.inOverflow`).
            guard let opened = action.menu, let entries = behind ? opened.inOverflow : opened.entries else { return nil }
            let menu = WinUIMenu(entries: entries)
            return (Int32(place), !behind && opened.opening == .longPress, menu)
        }
    }

    /// Gives each action's button holding a menu its menu.
    private func showMenus(of actions: [WinUIToolbarAction], places: [Int32], on handle: StateUIObjectRef) {
        let set = switch bar {
        case .titleBar: stateui_winui_title_bar_set_action_menu
        case .sheet: stateui_winui_sheet_set_action_menu
        case .pane: stateui_winui_split_set_action_menu
        case .foot: stateui_winui_bottom_toolbar_set_action_menu
        }
        for (place, longPress, menu) in Self.menus(of: actions, places: places) {
            menu.relayed { set(handle, place, longPress, $0, $1, $2, $3, $4, $5, $6, $7, $8, $9, $10) }
        }
    }
}
