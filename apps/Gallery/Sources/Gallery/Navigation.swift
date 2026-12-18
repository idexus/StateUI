// Where a gallery is, and every move it can make.
//
// This file is the gallery's whole navigation model, and there is nothing in the
// library like it - deliberately. A `NavigationStack` takes an ARRAY the author
// holds; a `SidebarView` takes a `Bool`; a `TabView` takes a value of the
// author's own type. What is in those, what the moves are called and what a move
// means are this application's business, so they are written here.
//
// Which is the answer to "where is the router?": an application that wants one
// writes it, in about forty lines, with its own names. The library ships
// containers and bindings and no router at all - a second one under a library
// name would be the second way to do something, which this library refuses.

import StateUI

/// A place the menu can choose: one row, one page under it.
///
/// A VALUE, and it has to be one - the detail page is rebuilt from it on every
/// render, and a menu row asks `nav.showing(.home)` to know whether it is the
/// row the user is on - a question this application answers, because this
/// application is what holds the section.
enum GallerySection: Hashable {
    /// What the gallery opens with, and the ROOT of the main stack - a group is
    /// pushed on top of it rather than replacing it, because choosing a group
    /// promises a page on the stack and a back button then honors that move.
    case home

    /// The page the menu lists only when it is told to - see `SidebarViewSample`.
    case hidden

    /// The tabs demonstration, which is the one section arranged as a
    /// `TabView` rather than as a stack. See `MainPage.detail`.
    case tabs
}

/// A page pushed on TOP of a section, with a back button over it.
///
/// The parameters ride as associated values, which is the whole difference from
/// a route string: a dictionary of parameters is checked by nobody, and this is
/// a compiler-checked enum whose `destination` closure must answer every case.
enum Route: Hashable {
    /// One group of samples, by the route in `Catalog` - `.group("layout")`.
    ///
    /// A ROUTE rather than a section: choosing a group - a card on the home
    /// page, a row of the menu - PUSHES it, and the platform's back button
    /// leads home. An associated value rather than one case per group,
    /// because adding a group is a line in the catalog and must not be a change
    /// here.
    case group(String)

    /// One sample's page, by the id it is filed under in `Catalog`.
    case sample(String)

    /// One step of the drill-down - see `LevelPage`.
    case level(Int)

    /// A thing chosen from the search box - see `SearchSample`.
    case item(String)

    /// One page of the toolbar's layers, by its depth - see `ToolbarLayersSample`.
    case layer(Int)

}

/// One tab of the tabs demonstration.
///
/// The tabs are a collection of the AUTHOR's type and the selection is a binding
/// of it - so what shows is `tab == .second`, not an index into a list somebody
/// has to keep in step. See `MainPage.tabs`, which is the one place in the
/// gallery where the detail page is not a stack.
enum DemoTab: Hashable {
    /// The tab holding a navigation stack of its own.
    case stack

    /// The plain one beside it, which is what shows that a tab keeps its place.
    case second

    /// One the user added, by number. What makes the LIST something that
    /// changes rather than a fixed set - see `TabsControls`.
    case extra(Int)

    /// The two the tabs open with, and what `Reset` puts back.
    static let opening: [DemoTab] = [.stack, .second]

    /// What the tab is called.
    ///
    /// The same words the tab's page gives its `pageTitle`, so the list this
    /// demonstration prints and the platform's own tab strip can be read against
    /// each other - which is the whole of the measurement.
    var caption: String {
        switch self {
        case .stack: return "Stack"
        case .second: return "Second"
        case .extra(let number): return "Extra \(number)"
        }
    }
}

/// Where one gallery is, and the moves that change it.
///
/// A CLASS OF `@State` PROPERTIES, held by its gallery window. Each property
/// has its own readers: a page that reads `nav.path` is built again when the
/// path moves and a menu row that reads `nav.section` when the section does -
/// and `nav.$path` is the state itself, handed to the `NavigationStack` that
/// shows it. A second gallery holds a `Navigation` of its own.
///
/// Every move is a plain assignment. Navigation is state this side owns, so no
/// handler waits for a parallel routing system; the next render moves the
/// native surface.
@MainActor
final class Navigation {
    /// Which section the menu has chosen.
    @State var section: GallerySection = .home

    /// What is pushed on top of it, deepest last. A platform back gesture
    /// truncates this by itself: the host reports the depth that SURVIVED and
    /// `NavigationStack` writes it back through `$path`, so this array is never
    /// a stale copy of where the user is.
    @State var path: [Route] = []

    /// Whether the menu is showing. Native presentation changes write back.
    @State var menuOpen = false

    /// Whether the menu lies over the page - on a phone, in a narrow window -
    /// and so closes once the user has chosen; beside the page it stays
    /// open, the way a sidebar does. The sidebar view writes it as the
    /// platform places the menu for the room.
    @State var menuOverlays = false

    /// Whether the sidebar view's bar offers the button showing and hiding the
    /// menu - see `SidebarViewSample`, which is where the switch that writes
    /// it lives.
    @State var showsMenuButton = true

    /// Whether every sample's page stands its title at the bar's start - see
    /// `ToolbarSample`, which is where the switch that writes it lives.
    @State var titleAtStart = false

    /// Whether the menu lists the row that is hidden by default - see
    /// `SidebarViewSample`, which is where the switch that writes it lives.
    @State var listsHiddenRow = false

    // listing: Navigation.sheets
    /// Whether a page stands presented over all of it - the bars included,
    /// which is the whole difference from `push`. The user dismissing it
    /// writes false, the way a back gesture shortens a path.
    @State var presentsPage = false
    // listing: end

    /// Whether the window's notice stands over every page - the Window
    /// overlay sample's switch, the window's own declaration.
    @State var windowNotice = false

    /// Whether the window asks its user before it closes - the Closing
    /// sample's switch, which the window's page answers by.
    @State var asksBeforeClosing = false

    /// The tabs the demonstration is showing, in order - the LIST a
    /// `TabView` is built over, held as state so that the user can change
    /// it while a tab is selected. See `TabsControls`.
    @State var tabs: [DemoTab] = DemoTab.opening

    /// Which of them is showing. The tabs write it when the user taps one,
    /// and the gallery writes it to move them from code - the same state both
    /// ways, which is what `TabView.selection` is.
    @State var tab: DemoTab = .stack

    /// What the stack tab has pushed - its own array, which is what makes each
    /// tab keep its place: the stacks are separate because the ARRAYS are
    /// separate, with nothing in the library deciding it.
    @State var tabsPath: [Route] = []

    /// What the last change to the tab list sent to the host, in one line, for
    /// `TabsControls` to print. Written by the moves below and by nothing else.
    @State var tabsNote = "nothing has changed the tabs yet"

    /// Goes to a section, from the top, with the menu closed behind it.
    ///
    /// The path is emptied on purpose: choosing a section from the menu starts
    /// it again, so "go home" is one move and lands where the user expects.
    /// An app that would rather each section KEPT its stack holds one array per
    /// section instead - the tabs do exactly that, in `tabsPath`.
    func open(_ wanted: GallerySection) {
        section = wanted
        path = []
        if menuOverlays { menuOpen = false }
    }

    /// Goes to a group of samples, ON TOP OF HOME.
    ///
    /// The whole difference from `open`: home is the root of the main stack, so
    /// a group is a page pushed onto it and the back button leads home from
    /// anywhere. Chosen from the MENU it is still one move - the path is
    /// replaced rather than appended, so picking a second group from inside the
    /// first does not stack them - and chosen from a home card it is an ordinary
    /// `push`.
    func openGroup(_ route: String) {
        section = .home
        path = [.group(route)]
        if menuOverlays { menuOpen = false }
    }

    /// The links this window was given, newest last - what the Links sample
    /// lists.
    @State var links: [String] = []

    /// A link this window was given: noted, and the sample it names shown over
    /// its group - the window's own move, the back button leading to the group
    /// and home. A link naming no sample of `catalog` moves nothing.
    func follow(link address: String, in catalog: Catalog) {
        links.append(address)
        guard let id = GalleryLink.sample(in: address),
              let group = catalog.groups.first(where: { $0.samples.contains { $0.id == id } })
        else { return }

        section = .home
        path = [.group(group.route), .sample(id)]
        if menuOverlays { menuOpen = false }
    }

    /// Pushes a page on top of whatever is showing.
    ///
    /// There is deliberately no `back()` beside it. A page that offers a way
    /// back takes the ARRAY IT IS ON as a binding and shortens that - see
    /// `LevelPage` - because the gallery has two stacks, the main one and the
    /// one inside a tab, and "back" means the one the page is a member of. The
    /// platform's own back button needs none of this: the host reports the depth
    /// that survived and `NavigationStack` truncates the right array itself.
    func push(_ route: Route) {
        path.append(route)
    }

    /// Back to the beginning: the home page with nothing on top of it.
    func home() {
        open(.home)
    }

    /// Whether Escape goes back from the page on top: the Key presses sample's, the one page showing an arrangement
    /// taking a key.
    var escapeGoesBack: Bool {
        path.last == .sample(KeyPressSample.id)
    }

    /// Back from the page on top, where Escape goes back from it - asked again as the key comes, so a second
    /// Escape takes nothing more.
    func goBackOnEscape() {
        if escapeGoesBack { path.removeLast() }
    }

    /// Whether a section is the one showing - what draws a menu row as chosen.
    ///
    /// Home answers this only when nothing is pushed over it: with a group on
    /// the stack the user is IN that group, and the menu says so on the
    /// group's own row.
    func showing(_ wanted: GallerySection) -> Bool {
        wanted == .home ? section == .home && path.isEmpty : section == wanted
    }

    /// Whether a group is the one showing - the same question for the rows that
    /// are routes rather than sections.
    func showingGroup(_ route: String) -> Bool {
        section == .home && path.first == .group(route)
    }

    // MARK: - The tab list, which the user changes

    /// Adds a tab at the END, numbered past whatever is already there.
    ///
    /// The selected tab keeps its index, so `TabView.selection` writes the
    /// same number as last render and the differ sends NO selection at all -
    /// which is the case a tab list has to survive.
    func addTab(showing: DemoTab) {
        let was = tabs
        tabs.append(.extra(nextTabNumber()))
        noteTabMove("add at the end", was: was, showing: showing)
    }

    /// Adds one BEFORE the tab given, which moves everything after it along.
    func insertTab(before: DemoTab, showing: DemoTab) {
        let was = tabs

        guard let at = tabs.firstIndex(of: before) else { return }

        tabs.insert(.extra(nextTabNumber()), at: at)
        noteTabMove("insert before \(before.caption)", was: was, showing: showing)
    }

    /// Takes a tab out - the one being looked at, or another one.
    ///
    /// The last tab stays: a tab bar with nothing in it draws no page, so there
    /// would be nothing left to press.
    func closeTab(_ which: DemoTab, showing: DemoTab) {
        let was = tabs

        guard tabs.count > 1 else { return }

        tabs.removeAll { $0 == which }
        noteTabMove("close \(which.caption)", was: was, showing: showing)
    }

    /// Turns the list end for end, which is the move that leaves a MIDDLE tab
    /// where it was - the one case in which the arrangement changes and the
    /// selection index does not.
    func reverseTabs(showing: DemoTab) {
        let was = tabs
        tabs.reverse()
        noteTabMove("reverse", was: was, showing: showing)
    }

    /// Puts the two opening tabs back, showing the first.
    func resetTabs() {
        let was = tabs
        tabs = DemoTab.opening
        tab = .stack
        noteTabMove("reset", was: was, showing: .stack)
    }

    /// The next free number for an added tab.
    private func nextTabNumber() -> Int {
        let used = tabs.compactMap { tab -> Int? in
            if case .extra(let number) = tab { return number }
            return nil
        }

        return (used.max() ?? 0) + 1
    }

    /// Writes the one line `TabsControls` prints, working out what the move put
    /// to the host the same way `TabView.selection` does.
    private func noteTabMove(_ what: String, was: [DemoTab], showing: DemoTab) {
        let before = was.firstIndex(of: showing)
        let after = tabs.firstIndex(of: showing)

        let sent: String
        switch (before, after) {
        case (_, nil):
            sent = "selectedTab: not sent - the selection names no tab"
        case (let from?, let to?) where from == to:
            sent = "index \(from) → \(to) · selectedTab: NOT SENT"
        case (let from?, let to?):
            sent = "index \(from) → \(to) · selectedTab: \(to)"
        default:
            sent = "selectedTab: \(after ?? 0)"
        }

        tabsNote = "\(what) · \(sent)"
    }
}

extension Navigation {
    /// Opens a sample nobody asked for - the menu's last row and the title
    /// bar's chip both call it. Flattened, so every sample is as likely as
    /// every other - picking a group first would favor whatever is in the
    /// shortest one - and drawn from what `formFactor` shows, so a phone is never
    /// surprised with a page about desktop chrome.
    ///
    /// A method on values both callers already hold: a closure handed down
    /// would be an input nothing can compare, and every view holding one would
    /// be built again with its parent.
    ///
    /// Two assignments: the menu closes and the page goes on the stack, and
    /// the next render is what moves the screen.
    func surprise(from catalog: Catalog, on device: Device) {
        guard let sample = catalog.groups
            .flatMap({ $0.shown(on: device) })
            .randomElement()
        else { return }

        if menuOverlays { menuOpen = false }
        push(.sample(sample.id))
    }
}
