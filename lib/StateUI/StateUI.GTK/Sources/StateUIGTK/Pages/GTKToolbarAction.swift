// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// One action a page's header bar performs for the page.
@MainActor
struct GTKToolbarAction {
    /// The toolbar item the action stands for, which hears it chosen.
    weak var item: MountedElement?
    let title: String

    /// The picture the button shows; nil for the title alone.
    var icon: HostPicture? = nil

    /// Whether the title stands beside the picture.
    var showsTitle = false
    let isEnabled: Bool

    /// Whether the action destroys something: libadwaita's `destructive-action` colors its button.
    let isDestructive: Bool
    /// A setting's state - its button a toggle button, pressed in while on; nil for an action.
    let isOn: Bool?

    /// The menu its button opens; nil for an action holding none.
    let menu: GTKToolbarMenu?

    /// Whether it is words nobody chooses (`ToolbarLabel`): a label on the bar, an entry nobody can choose behind its
    /// More.
    let isLabel: Bool

    /// Whether it stands in a lone item's own group, not one its author declared (`ToolbarGroupContract.standsAlone`).
    let standsAlone: Bool

    /// The action of `item` as its bar's button shows it, read as a menu's entry is (`MenuEntry`).
    init(_ item: MountedElement) {
        let entry = MenuEntry.entry(of: item)
        self.item = item
        title = entry.title
        icon = item.showsActionPicture ? entry.icon : nil
        showsTitle = item.showsActionWords
        isEnabled = entry.isEnabled
        isDestructive = entry.isDestructive
        isOn = item.type == .toolbarToggle ? entry.isOn == true : nil
        isLabel = item.type == .toolbarLabel
        standsAlone = item.parent?.value(.standsAlone)?.bool == true
        let opening = ButtonMenu.opening(of: item)
        menu = opening == .none ? nil : GTKToolbarMenu(
            opening: opening, showsArrow: ButtonMenu.showsArrow(item), entries: ButtonMenu.entries(of: item),
            inOverflow: ButtonMenu.inOverflow(item))
    }

    /// Tells the item it was chosen.
    func perform() {
        item?.gtk.choose()
    }

    /// Whether two actions draw the same button. The item an action stands for is taken again on every composition.
    func draws(like other: GTKToolbarAction) -> Bool {
        title == other.title && icon == other.icon && showsTitle == other.showsTitle && isEnabled == other.isEnabled
            && isDestructive == other.isDestructive && isOn == other.isOn && menu?.said == other.menu?.said
            && isLabel == other.isLabel && standsAlone == other.standsAlone
    }
}

/// The menu a bar's button opens: how it opens, whether its arrow shows, its entries, and what it offers behind the
/// bar's overflow (`ButtonMenu`).
@MainActor
struct GTKToolbarMenu {
    let opening: MenuOpening
    let showsArrow: Bool
    let entries: [MenuEntry]
    let inOverflow: [MenuEntry]?

    /// Everything the menu shows: a bar keeps its button while it says the same.
    struct Said: Equatable {
        let opening: MenuOpening
        let showsArrow: Bool
        let entries: [MenuEntry.Said]
        let inOverflow: [MenuEntry.Said]?
    }

    var said: Said {
        Said(
            opening: opening, showsArrow: showsArrow, entries: entries.map(\.said), inOverflow: inOverflow?.map(\.said))
    }
}

/// What a page's header bar shows: the page's title and the line under it, the groups of actions
/// at each edge, the overflow behind the bar's menu, whether the bar shows at all and whether it offers the way back
/// - and the tabs beneath it.
@MainActor
struct GTKPageChrome {
    var title = ""

    /// Whether the header bar shows the title; the window keeps it for the system all the same.
    var showsTitle = true

    /// The page's search on its bar, its field; nil for none.
    var search: GTKView?

    /// The switchers of the tabbed views the page stands in, the outermost first, in a bar of their own beneath the header
    /// bar; none for a page in no tabs.
    var tabRows: [GTKView] = []

    /// The page whose rows the bars show their edges by.
    weak var page: GTKPageView?

    /// The groups of actions at the bar's start and at its end, each in reading order, and behind its More, each a
    /// section of its menu.
    var leading: [[GTKToolbarAction]] = []
    var trailing: [[GTKToolbarAction]] = []
    var overflow: [[GTKToolbarAction]] = []

    /// The actions of the bar at the page's foot (`.toolbar(.bottom)`), as the header bar's stand.
    var foot = GTKBottomToolbarActions()

    /// The menus the page's path declares, which stand in the bar's main menu; none for no main menu.
    var mainMenu: [MenuEntry] = []
    var showsBar = true

    /// Whether the bar is another frame's to show - the stack's page's, over a tab that is a stack.
    var barStandsElsewhere = false
    var offersBack = true
    var offersClose = true

    /// What the bar is painted in, and what stands on it in; nil for the platform's.
    var barBackground: MemberValue?
    var barForeground: MemberValue?

    /// The sidebar view's sidebar, where this page's header bar offers its toggle - the detail's: whether it shows,
    /// and what turns it.
    var sidebar: (shows: Bool, toggle: () -> Void)?
}

/// The actions of a page's bar at its foot: its groups at its start and at its end, and those behind its More, each a
/// section of its menu.
@MainActor
struct GTKBottomToolbarActions {
    var inSidebar = false
    var leading: [[GTKToolbarAction]] = []
    var trailing: [[GTKToolbarAction]] = []
    var overflow: [[GTKToolbarAction]] = []

    /// The bar's search - its field, how many of the trailing groups stand before it, and whether it always collapses;
    /// nil for none.
    var search: (field: GTKView, place: Int, collapses: Bool)?

    /// Whether it holds nothing.
    var isEmpty: Bool { leading.isEmpty && trailing.isEmpty && overflow.isEmpty && search == nil }

    init(
        leading: [[GTKToolbarAction]] = [], trailing: [[GTKToolbarAction]] = [], overflow: [[GTKToolbarAction]] = [],
        search: (field: GTKView, place: Int, collapses: Bool)? = nil
    ) {
        (self.leading, self.trailing, self.overflow, self.search) = (leading, trailing, overflow, search)
    }

    /// A bar's actions as the chrome names them: its groups at either edge, and those behind its More.
    init(_ actions: ChromeActions) {
        let groups = { (side: [BarPart]) in
            BarPart.groups(of: side, leavingRoomOn: "GNOME's header bar").map { $0.map(GTKToolbarAction.init) }
        }
        self.init(
            leading: groups(actions.start), trailing: groups(actions.end),
            overflow: actions.overflowSections.map { $0.map(GTKToolbarAction.init) },
            search: actions.search.flatMap { search in
                search.gtk.view.map { ($0, actions.groupsBeforeSearch, search.alwaysCollapses) }
            })
    }

    /// Whether it draws as `other` does.
    func draws(like other: GTKBottomToolbarActions) -> Bool {
        let groups = { (one: [[GTKToolbarAction]], two: [[GTKToolbarAction]]) in
            one.count == two.count && zip(one, two).allSatisfy { pair in
                pair.0.count == pair.1.count && zip(pair.0, pair.1).allSatisfy { $0.draws(like: $1) }
            }
        }
        return inSidebar == other.inSidebar && search?.field === other.search?.field && search?.place == other.search?.place
            && search?.collapses == other.search?.collapses
            && groups(leading, other.leading) && groups(trailing, other.trailing) && groups(overflow, other.overflow)
    }
}
