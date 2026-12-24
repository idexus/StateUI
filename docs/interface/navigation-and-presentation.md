# Navigation and presentation

Navigation and presentation are readable application state. StateUI does not
store a second router or command history beside that state. A host materializes
native containers and reports committed user actions back to the same
bindings.

## Navigation stack

`NavigationStack` renders a root page plus one destination for every element of
a typed path:

```swift
enum Route: Hashable {
    case note(Int)
    case settings
}

struct HomePage: View {
    @Binding var path: [Route]
    var body: some View { Button("Open note 42") { path.append(.note(42)) } }
}

struct NotePage: View {
    let id: Int
    @Binding var path: [Route]
    var body: some View { Button("Settings") { path.append(.settings) } }
}

struct SettingsPage: View {
    @Binding var path: [Route]
    var body: some View { Button("Back to the start") { path = [] } }
}

struct MainPage: View {
    @State private var path: [Route] = []

    var body: some View {
        NavigationStack($path) {
            HomePage(path: $path)
        } destination: { route in
            switch route {
            case .note(let id): NotePage(id: id, path: $path)
            case .settings: SettingsPage(path: $path)
            }
        }
    }
}
```

An arrangement of pages - `NavigationStack`, `TabView`, `SidebarView` - wears
`Arrangement`. What is written on it stays its own: an inset along one of
its edges stands around its pages and its bars - under the window's bar where
the window shows them itself, as on the Mac and the Web - and stays as they
change, so a field in it keeps the keyboard through a push. The arrangement's
own modifiers follow it in any order:

```swift
struct OfflinePage: View {
    @State private var path: [Int] = []

    var body: some View {
        NavigationStack($path) {
            Text("Home")
        } destination: { number in
            Text("Note \(number)")
        }
        .safeAreaInset(edge: .top) {
            Text("You are offline")
        }
        .barBackground(.indigo)
    }
}
```

Navigation operations are ordinary array operations:

```swift
enum Route: Hashable {
    case note(Int)
    case settings
}

var path: [Route] = []

path.append(.note(42))  // push
path.removeLast()       // pop
path = []               // return to root
```

The root always exists. Each destination is identified by its route and stack
depth, so the same route may appear more than once without sharing page state.
A page position - what a window shows, a stack's root and destinations, a tab,
either half of a sidebar view, a sheet - shows one page: an `if`/`else` or a
`switch` there chooses among pages, each a page of its own, so swapping
branches makes the page anew even where both are the same view. An `if` with
no `else` does not compile there: a position always shows a page. An
arrangement stands there as the page itself, written there or as the `body` of
the view written there, and nowhere else.
A committed native back action truncates the bound path. A cancelled
interactive gesture changes neither the path nor the tree.

Pass the binding to every page that may change the path. A page that receives
only its value can read where it is, but cannot navigate on its owner's behalf.

## Tabs

`TabView` is built from a distinct collection of application values. A
selection binding says which one is showing:

```swift
enum Tab: Hashable, CaseIterable {
    case notes, search, settings
}

struct NotesPage: View { var body: some View { Text("Notes") } }
struct SearchPage: View { var body: some View { Text("Search") } }
struct SettingsPage: View { var body: some View { Text("Settings") } }

@State private var selected = Tab.notes

TabView(Tab.allCases) { tab in
    switch tab {
    case .notes: NotesPage()
    case .search: SearchPage()
    case .settings: SettingsPage()
    }
}
.selection($selected)
```

Assigning `selected` changes the visible tab. When the tab showing goes - the
tabs described without it - the platform shows another, the one at its place
or else the last, and the binding follows it; with no tabs it keeps its value
until they return. Tabs described in another order keep the tab showing, at
its new place - with a selection or without. A user-selected tab is reported
into that same binding, and `.onSelectionChanged { }` hears it after the
write - with a selection or without, written before it or after; assigning
the binding, or the user choosing the tab already shown, is heard by none.
`policy:` says what a handler that awaits does with the next one:

```swift
enum Place: Hashable, CaseIterable { case notes, search }

@State private var place = Place.notes
@State private var visited: Set<Place> = []

TabView(Place.allCases) { place in Text("\(place)") }
    .selection($place)
    .onSelectionChanged { visited.insert(place) }
```

Tab identity is the tab value, not its position, so
reordering distinct values retains their pages. Repeating a tab value would
claim one identity twice and is invalid application data.

A bar of tabs that selects a value and shows no pages of its own is a
[`Picker` of the kind `.tabBar`](controls-and-input.md#choices-and-ranges).

A tab can contain its own `NavigationStack` and path. That arrangement keeps a
separate stack per tab because each path belongs to the application's state,
not to the tab host.

## Sidebar view

`SidebarView` owns two pages. On a wide window the sidebar can stand beside
the detail. A narrow window can slide it over the detail. `.showsSidebar`
hands it a state saying whether the sidebar shows, both ways; without it the
platform shows and hides the sidebar itself. A sidebar view stands as the root of
a window or of a sheet, as the platforms place theirs: on a stack's page, in a
tab or in another sidebar view's detail it is left out, and StateUI says so. A
stack or tabs stand in its detail instead:

```swift
struct MenuPage: View {
    @Binding var showsSidebar: Bool
    var body: some View { Button("Close") { showsSidebar = false } }
}

struct MainPage: View { var body: some View { Text("Main") } }

@State private var menuOpen = false

SidebarView(sidebar: {
    MenuPage(showsSidebar: $menuOpen)
}, detail: {
    MainPage()
})
.showsSidebar($menuOpen)
```

The sidebar is a page, so its header, rows, and actions are composed from the
same controls as any other page. A sidebar view has no title or icon of its own,
as nothing presents it as an item: its pages name themselves - the sidebar's
title its bar, the detail's the window - so `.pageTitle` and `.pageIcon`
written on a sidebar view say nothing, and StateUI says so. It takes the ground of
its pages (`.pageBackground`) and the links its window is given
(`.onLinkOpened`). StateUI does not require a special menu-item
model. A committed native show or hide writes `menuOpen`; assigning the state
shows or hides the sidebar.

The host adapts presentation to the available space. The state contract stays
the same whether the two pages are temporarily overlaid or persistently side
by side. On AppKit the sidebar runs the window's full height
beside the detail, shown and hidden by the system sidebar button in the
window's toolbar; a window wide enough for both panes opens with the sidebar
shown, and after that the user and the binding decide. On Windows the
sidebar stands beside the detail in a wide window, which opens with it shown;
in a narrow one it opens over the detail from the navigation button beside the
back button in the title bar, and the same button or a click outside it closes
it.
On a phone - iOS and Android alike - the sidebar slides over the detail from
the leading edge, the detail shaded behind it, and a tap on the shade closes
it; on an iPad or a wide tablet it stands beside the detail.

Where the sidebar stands is the host's to say: `.sidebarOverlays(into: $over)`
writes into a state whether it lies over the detail now, as the platform
places it for the room - true on a phone and in a narrow window, false
beside the detail, changing as the window is resized or the device turned.
A sidebar row reads it to close a sidebar lying over the page once the user
has chosen, and to leave one beside the page open:

```swift
enum Section { case inbox, archive }

struct MenuPage: View {
    @Binding var showsSidebar: Bool
    @Binding var overlays: Bool
    @State private var section = Section.inbox

    var body: some View {
        Button("Archive") {
            section = .archive
            if overlays { showsSidebar = false }
        }
    }
}

struct MainPage: View { var body: some View { Text("Main") } }

@State private var menuOpen = false
@State private var menuOverlays = false

SidebarView(sidebar: {
    MenuPage(showsSidebar: $menuOpen, overlays: $menuOverlays)
}, detail: {
    MainPage()
})
.showsSidebar($menuOpen)
.sidebarOverlays(into: $menuOverlays)
```

Nothing the application writes into the state reaches the host; it is the
platform's report alone.

The sidebar view's bar offers the platform's toggle for the sidebar - the
toolbar's sidebar button on a Mac, the navigation button in a Windows title
bar, ☰ at the start of a phone's bar - unless `.showsSidebarToggle(false)`
takes it away. A value from a state keeps it to some pages, as to the root
of the detail's stack, leaving a page pushed over it the way back alone:

```swift
struct MenuPage: View {
    @Binding var showsSidebar: Bool
    var body: some View { Text("Mailboxes") }
}

struct InboxPage: View { var body: some View { Text("Inbox") } }

struct MailPage: View {
    let id: Int
    init(_ id: Int) { self.id = id }
    var body: some View { Text("Mail \(id)") }
}

@State private var menuOpen = false
@State private var path: [Int] = []

SidebarView(sidebar: {
    MenuPage(showsSidebar: $menuOpen)
}, detail: {
    NavigationStack($path) {
        InboxPage()
    } destination: {
        MailPage($0)
    }
})
.showsSidebar($menuOpen)
.showsSidebarToggle(path.isEmpty)
```

With no toggle the sidebar shows and hides by its binding - and by an edge
swipe where the platform has one, as iOS does; elsewhere the application's
own button is then the way in.

What the sidebar stands on is the sidebar view's to say, for each of the two
places, as a `Material` - a color, a gradient, a blur, glass:

```swift
struct MenuPage: View {
    @Binding var showsSidebar: Bool
    var body: some View { Text("Mailboxes") }
}

struct MainPage: View { var body: some View { Text("Main") } }

@State private var menuOpen = false

SidebarView(sidebar: {
    MenuPage(showsSidebar: $menuOpen)
}, detail: {
    MainPage()
})
.showsSidebar($menuOpen)
.sidebarBackground(.blur(.thin))          // beside the detail
.sidebarOverlayBackground(.blur(.thick))  // sliding over it
```

Left unsaid, beside the detail the window shows through, as a desktop sidebar
does; over it the sidebar stands on the window's background
(`window.background`) laid over the platform's drawer or overlay surface, so
the window's color reaches it and a clear window never leaves a sidebar over
the page with nothing under its words. A window saying no background leaves
the platform's own surface there. The sidebar page's own
`.pageBackground` still paints the page on top. A platform that blurs nothing
inside a window shows a blur as its color.

## Sheets

A view presents a page over the window - a sheet - while a state says so:

```swift
struct NotesPage: View {
    @State private var editing = false

    var body: some View {
        Button("New note") { editing = true }
            .sheet(isPresented: $editing) {
                VStack {
                    Text("A new note")
                    Button("Done") { editing = false }
                }
                .padding(24)
            }
    }
}
```

Writing false takes it away. The user takes it away too - a swipe down,
Escape, the system's way back - and that writes false, so the state always
says whether the sheet shows. The view presenting it leaving the screen takes
it away and writes false as well.

On a wide screen a sheet stands as large as its page asks, within the
platform's bounds; a page taller than they allow scrolls inside it. A sheet
holding a stack, tabs or a sidebar view - whose pages come and go - or a view
that takes the room it is given, such as a list or a map, stands at the
platform's standard size. On a phone a sheet rises from the bottom.

A sheet stands on its window's background (`window.background`), laid over
the platform's own sheet, so the application's color reaches the sheet as it
reaches its pages, and its words keep an opaque surface however clear the
window is. A window saying no background leaves the platform's own sheet.

A value presents a page made of it: nil takes it away, the user's dismissal
writes nil, and another value presents another page in its place:

```swift
struct Folders: View {
    @State private var opened: String?

    var body: some View {
        VStack {
            Button("Inbox") { opened = "Inbox" }
            Button("Sent") { opened = "Sent" }
        }
        .sheet(item: $opened) { name in
            Text(name).padding(24)
        }
    }
}
```

A sheet has no bar of its own. A `NavigationStack` in it brings one - the
stack's titles, its way back and its actions, nothing of them from around the
sheet - in the look of the bar over the view presenting the sheet, unless the
stack declares its own. Without one the actions a sheet's page declares for its
top bar stand nowhere, which the library says once; the bar at its foot
(`.toolbar(.bottom)`) shows either way:

```swift
struct SettingsButton: View {
    @State private var showsSettings = false
    @State private var path: [String] = []

    var body: some View {
        Button("Settings") { showsSettings = true }
            .sheet(isPresented: $showsSettings) {
                NavigationStack($path) {
                    Button("Account") { path.append("Account") }
                        .pageTitle("Settings")
                } destination: { name in
                    Text(name).pageTitle(name)
                }
            }
    }
}
```

The stack's bar offers a button closing the sheet - writing false, as every
dismissal does. A page the user must finish rather than leave says it offers
none, as it says whether it offers the way back:

```swift
struct SignUpSheet: View {
    @Binding var shown: Bool
    @State private var path: [Int] = []

    var body: some View {
        NavigationStack($path) {
            Button("Finish") { shown = false }
                .pageTitle("Sign up")
                .showsCloseButton(false)
        } destination: { step in
            Text("Step \(step)")
        }
    }
}
```

A sheet presented in a sheet stands over it, and so does one presented from
beneath while another shows: the last shown is on top. A view holds one
sheet - written again on the same view, the second stands in place of the
first - so two sheets stand on two views. One written on a composed view, a
`ViewScope` or an `if/else` stays as the view's body shows another branch
([What outlives a branch](composition-and-identity.md#what-outlives-a-branch)).
Closing a window takes away every sheet in it.

## Popovers

A view shows what `.popover(isPresented:)` describes in the platform's popover,
by the view, while the state holds true:

```swift
struct FiltersButton: View {
    @State private var filtering = false
    @State private var unreadOnly = false

    var body: some View {
        Button("Filters") { filtering = true }
            .popover(isPresented: $filtering) {
                VStack {
                    Toggle("Unread only", isOn: $unreadOnly)
                    Button("Done") { filtering = false }
                }
                .spacing(12)
                .padding(16)
            }
    }
}
```

Writing false takes it away. The user takes it away too - a tap or a click
beside it, Escape, the way back - and that writes false to the state, so
the state always says whether the popover shows; the view presenting it
leaving the screen writes false as well. Its content sizes it, and a phone
shows it as a popover too, by the view.

A value shows what the content makes of it: nil takes the popover away, the
user's dismissal writes nil, and another value shows another view in its
place:

```swift
struct Explanations: View {
    @State private var explained: String?

    var body: some View {
        HStack {
            Button("Sync") { explained = "Sync keeps your mail the same everywhere." }
            Button("Backup") { explained = "Backup saves a copy every night." }
        }
        .popover(item: $explained) { words in
            Text(words).padding(16)
        }
    }
}
```

A popover written on a composed view, a `ViewScope` or an `if/else` stays as
the view's body shows another branch, by the view it shows
([What outlives a branch](composition-and-identity.md#what-outlives-a-branch)).

## Over every page

A view declares what it lays over the window with `.overlays { }`, built
with the state it follows - a notice comes and goes with its state:

```swift
struct OfflineNotice: View {
    @Binding var shown: Bool

    var body: some View {
        HStack {
            Text("Working offline")
            Button("Dismiss") { shown = false }
        }
        .spacing(12)
        .alignment(horizontal: .center, vertical: .top)
    }
}

struct LibraryPage: View {
    @State private var offline = false

    var body: some View {
        Toggle($offline)
            .overlays {
                if offline {
                    OfflineNotice(shown: $offline)
                }
            }
    }
}
```

Declared on a window's page, the overlays stand over every page the window
shows, under its sheets, and live as long as the window; declared on a page,
they stand while that page is shown and go with it - a page pushed over it
takes them away, and going back brings them again. Declared on a sheet's
page, they stand over that sheet and go with it. Those declared further in
stand over those declared around them, and `.zIndex` reorders the views of
one declaration. Each view has the whole area of the window or the sheet
and stands where its alignments put it. A click beside it goes on to what
is under it. A docked inspector stands over the window's overlays, under
its sheets.

## Page titles and navigation furniture

A view shown as a page says what its page is by modifier - `.pageTitle("Notes")`
([What a view says of its page](application-and-sessions.md#what-a-view-says-of-its-page)).
An arrangement is a page already, and takes its title and icon the same way -
but for a sidebar view, whose panes' pages name themselves:

```swift
enum SettingsRoute: Hashable { case account, privacy }

struct SettingsHome: View {
    @Binding var path: [SettingsRoute]
    var body: some View { Button("Account") { path.append(.account) } }
}

struct SettingsDestination: View {
    let route: SettingsRoute
    var body: some View { Text("\(route)") }
}

@State private var settingsPath: [SettingsRoute] = []

NavigationStack($settingsPath) {
    SettingsHome(path: $settingsPath)
} destination: { route in
    SettingsDestination(route: route)
}
.pageTitle("Settings")
.pageIcon("settings.png")
```

The container's title and icon describe it when it is an item in another
container, such as a tab. The title shown for the top page of a navigation
stack is the one its own view says. Its `.pageBackground` is what each of its
pages that says none stands on - the nearest arrangement's, as a bar's look
is - so a stack in a sheet grounds every page it pushes with one modifier:

```swift
struct DraftPage: View { var body: some View { Text("Draft") } }

struct StepPage: View {
    let step: Int
    init(_ step: Int) { self.step = step }
    var body: some View { Text("Step \(step)") }
}

let paper = Color(hex: 0xFBF7EE)
@State private var path: [Int] = []

NavigationStack($path) {
    DraftPage()
} destination: { step in
    StepPage(step)
}
.pageBackground(.color(paper))
```

Declare search on the page that uses the query, on the bar it should stand
on: `.toolbar` for the page's top bar, `.toolbar(.bottom)` for the bar at its
foot, `.toolbar(.searchEdge)` for the one the platform searches a page from -
the foot on an iPhone, the top elsewhere:

```swift
@State private var query = ""

Text(query.isEmpty ? "All notes" : "Results for \(query)")
    .pageTitle("Notes")
    .toolbar(.searchEdge) {
        SearchField($query).placeholder("Search notes")
    }
```

## Toolbars

A page's actions are declared where the state they follow lives, with
`.toolbar { }` on the page's view. Each item - a `Button`, an action, a
`Link`, an action opening its address, a `Toggle`, a setting, or a `Text` or a
`Label`, words standing where an action would - is a `ToolbarItem` and stands
alone or in a `ToolbarGroup`. An extension's own item is one where its node is
a bar's own element (`ToolbarButtonContract`, `ToolbarToggleContract`,
`ToolbarLabelContract`); any other, a view of yours among them, stands on no
bar, which is said. Given its
place by `.placement` or `.hidesWithSidebar`, it is a `Placed` item, which takes
what the item takes, in any order. A `ToolbarBuilder`
collects the bar's `ToolbarContent`, and a `ToolbarGroupBuilder` a group's
`ToolbarGroupContent`, items only, so a group holds no group:

```swift
@State private var hasChanges = false
func save() async throws {}
func delete() async throws {}

VStack { … }
    .toolbar {
        Button("Save", policy: .ignoreWhileRunning) { try await save() }
            .id("save")
            .isEnabled(hasChanges)
        Button("Delete", policy: .ignoreWhileRunning) { try await delete() }
            .id("delete")
            .placement(at: .overflow)
            .role(.destructive)
    }
```

A bar's item and a menu's entry say their words, their picture - a control's
by its `Label` -, `.isEnabled` and `.keyboardShortcut` the same way. An extension's own item takes them from
`ItemElement`, and `.role` from `ActionElement`.

A `Spacer` on a bar is the bar's room, standing in a group of its own:

```swift
func save() {}
func clear() {}

VStack { … }
    .toolbar(.bottom) {
        Spacer()
        Button("Save") { save() }
        Spacer().width(12)
        Button("Clear") { clear() }
    }
```

Room is the bar's own flexible space, sharing the free room as the bar shares
it - with `.width(12)` its fixed space - where the bar keeps room among its
items: on a Mac's window bar and its bar at a page's foot, and on the bar at a
page's foot on iPhone, iPad and the Web. Bars that stand their buttons at their edges
keep none, and say so in the platform contract. A bar takes no `Separator`:
its groups already stand apart; a `ToolbarGroup` takes no `Spacer`: its items
share one background.

A `Button` written on the bar is the same action: `Button("Save") { save() }`
is the bar's Save, its words and being enabled from a state too
(`Button($title) { save() }.isEnabled($canSave)`), its picture, its own menu -
a split Save keeps its click and its menu - its look and the states it is in.
`.placement` and `.hidesWithSidebar` give the button with its place,
`Placed<Button>`, as they do every item; it takes what the button takes,
so being enabled, a role or an `.id` reads the same said before them or after.
What a page
gives a button and a bar does not show - a width, a window's role - is left
out, said by name; a button with neither words nor a picture stands on no bar. An item shown from a
state, `.isVisible($offersClear)`, comes and goes with it, a group of its own
with it.

The items are built with the body declaring them, so an item follows the state
it reads - Save enables itself as `hasChanges` moves, with nothing written by
hand. They stand on the bar while their page is shown, and when the page goes
its actions go with it: a page pushed onto a stack shows its own and none of
the page under it. Written on a `NavigationStack` or a `TabView`, `.toolbar`
declares items for every page it shows, standing further out than each page's
own. A page in no stack - a window's own, or a tab's - has a bar of its own
while it has an action or a search to show on it; a sheet's needs a
[stack](#sheets).

Each item says where it stands with `.placement` - at the bar's `.start`, its
`.end`, unsaid, or behind its `.overflow` menu - and an `order` among the
others there, lower first; at the same order a page's views further out stand
at the edge and those further in nearer the title. A `ToolbarGroup` stands its
items together on one background where the platform groups a bar's actions -
macOS and iOS on one piece of glass, WinUI on one capsule, which a group of
one keeps - and behind the overflow it is a section of the menu. An item
declared alone stands in a group of its own, bare on WinUI, and an item in a
group stands where its group does:

```swift
func bold() {}
func italic() {}
func share() {}

VStack { … }
    .toolbar {
        ToolbarGroup {
            Button("Bold") { bold() }
            Button("Italic") { italic() }
        }
        .placement(at: .start)
        Button("Share") { share() }
    }
```

A sidebar view stands under one bar in two parts, over its sidebar and over its
detail. A page's items stand in its own column's part, and a sidebar view's own
over every page of the part they name - the detail's, unsaid - beside the
page's own, at the edge. An item naming the other part stands there, and one
whose part changes moves to it. While the sidebar is not shown its part's items
stand at the start of the detail's, or hide with it where they say
`hidesWithSidebar(true)`:

```swift
import StateUI

struct Library: View {
    @State private var showsFolders = true

    var body: some View {
        SidebarView {
            Text("Folders").pageTitle("Library")
        } detail: {
            Text("Books").pageTitle("All books")
        }
        .showsSidebar($showsFolders)
        .toolbar {
            Button("Add folder") {}.placement(.sidebar).hidesWithSidebar(true)
            Button("Account") {}
        }
    }
}
```

A part said on a page that stands in no sidebar view changes nothing. Give stable
identities to items whose list can change.

An item given an `icon` shows the picture alone on the bar; its words stay its
name to assistive technology and its tip. `shows(.textAndIcon)` asks for the words
beside the picture where the platform's bar shows both - Android where the bar
has room, WinUI, GTK and the Web for each item. A Mac leaves that choice to the user,
through the toolbar's own display mode, and an iPhone's bar shows a picture or
words, so there the item keeps its picture alone. `shows(.textOnly)` asks for
its words alone, its picture left out, on every platform; behind the overflow
the item is an entry of its menu and shows its picture as every entry there.
An item with no picture always shows its words.

```swift
func add() {}

VStack { … }
    .toolbar {
        Button {
            add()
        } label: {
            Label("Add", icon: "add.png")
        }
        .shows(.textAndIcon)
    }
```

A setting on the bar is a `Toggle` written there: on or off as its `isOn`
says, and given a binding, choosing it turns the state over. It stands as the
platform's two-state button -
selected on iOS, an `AppBarToggleButton` on Windows, a toggle button in
GNOME's header bar, a pressed button on the Web - and shows its label's picture,
`.offIcon(_:)` giving it another for off; behind the overflow it
stands checked or not, as it does in a menu. A Mac's toolbar item holds no
state of its own: it shows the picture of its state, and one with a single
picture stands out while on; Android's bar shows the state by the picture
alone.

```swift
@State private var showsInspector = false

VStack { … }
    .toolbar {
        Toggle(isOn: $showsInspector) { Label("Inspector", icon: "sidebar_filled.png") }
            .offIcon("sidebar.png")
    }
```

`.placement` and `.hidesWithSidebar` place it, `.keyboardShortcut` gives it
its keys and `.shows` what it shows, as a button's; what it wears of a page's
look that a bar's item does not - a form, a tint - is left out, said by name.

A `Button` on the bar holds a menu as it does on a page
([A button's menu](interaction-and-actions.md#a-buttons-menu)): it splits, its
click its own action and its menu beside it; its `.contextMenu` is the menu its
held press opens. A toolbar button with both modifiers keeps its `.menu`.
A `Menu` holds only its own entries. A `Menu` on the bar is the button whose click opens its menu,
an arrow saying so unless `showsMenuArrow(false)`. Behind the overflow it is a submenu under its words,
its own action first. A Mac draws the arrow on its toolbar's menu item, GTK and
the Web on theirs; iOS, Android and WinUI draw none on a bar. A bar that has no
split part - iOS and WinUI - opens a split item's menu held, and Android puts it
behind the overflow, the item's action on the bar.

```swift
@State private var order = "A to Z"
func save() {}
func saveCopy() {}

VStack { … }
    .toolbar {
        Menu("Sort") {
            Button("A to Z") { order = "A to Z" }
            Button("Z to A") { order = "Z to A" }
        }
        Button("Save") { save() }
            .menu { Button("Save a copy") { saveCopy() } }
    }
```

`.toolbar(.bottom) { }` stands its items on a bar at the page's foot - a
phone's bottom toolbar, a desktop's thin status bar - by the same rules:
groups, positions, order and the overflow. Where StateUI draws the bar's
buttons - the Web - its foot's stand as `barButtonStyle` says for the bar
at its top, and where nothing is said a desktop's stand bare, each lit under
the pointer and no group on a ground; a phone's are its toolkit's. Words nobody chooses are a
`Text`, on either bar, and words with a picture before them a `Label`;
behind the overflow each is an entry nobody can choose. Either is placed as
every item is. A bar's `Text` or `Label` keeps its words, its id, its name for
automation and the look a
bar's item wears - the words'
color and font, a background, a border, padding, or a toolbar style -
which a bar the application draws shows and a platform's own bar draws in its
own look, as it does a bar's buttons. What a bar cannot show - a line limit,
being enabled - is left out; what no bar honors - a handler, a handle - keeps
the words off the bar, and the library names each. Words
from a state, `Text($status)`, are read from it as the bar is described, so a
write changes the bar's words without building the page again. An [inset at the page's foot](#a-view-at-the-foot) stands
above it, both in the safe area. On iOS the bar is a navigation controller's
toolbar, which a page has in a `NavigationStack` and without one.

```swift
@State private var unread = 3
@State private var status = "Synced"
func compose() {}

VStack { … }
    .toolbar(.bottom) {
        Label("\(unread) unread", icon: .mail)
            .placement(at: .start)
        Text($status)
        Button("Compose") { compose() }
    }
```

A label's `iconSide`, `iconSize` and `iconSpacing` are its own among views; on a
bar the bar places and sizes its items, so they are left out there, by name.

On AppKit a page's furniture is its window's toolbar: the top page's title
names the window, the way back is the system's back item, the actions are
toolbar items - a space between two groups, a group at the start before the
flexible space - and those placed in the overflow sit in the toolbar's
overflow menu. Android's bar has no start beside its navigation button, so a
group at the start stands first among its actions. On AppKit, a tabbed
view on the window's page path shows its tabs in a row beneath the toolbar,
beside any sidebar, the tabs sharing its width with each picture beside its
title; one in a sidebar, a sheet or inside another tab is a tab view with its
tabs on the top edge of its content.

Every arrangement accepts a `barBackground` - a `Material`: a color, a
gradient, a blur, glass - and a `barForegroundColor` for its title and native
action affordances; a page's bar takes each from the nearest arrangement
around it that declares one, so a stack further in paints its own - a sidebar
takes only what its own sidebar view declares, and a stack in a sheet takes the
look of the bar over the view presenting the sheet. What the bar says is each
page's own ([The window's bar](application-and-sessions.md#the-windows-bar)).
Native tab selectors keep their selected and unselected states, legible over a
written background. Leaving the background unwritten preserves the platform's
material. A blur is the platform's own where its bars blur - iOS, iPadOS,
WinUI's acrylic, the Web's backdrop filter - and its color elsewhere; glass is
the platform's own bar where it has one. A gradient runs across each bar the
platform draws, its points fractions of that bar: in a sidebar view one across
the window where one bar spans it - AppKit's band, beneath a floating
sidebar's glass and over the detail, and WinUI's title bar - and one in each
pane where each pane has a bar of its own, on the iPad and GTK. Words
with no color written stand light on a dark gradient and dark on a light one,
by its colors on the whole. A written material stands where the
bars stand and nowhere else - on AppKit the band the title bar and toolbar
cover, under a floating sidebar's glass too, with the page's title in
`barForegroundColor` on it - while the toolbar's own items keep the system's
look. What the window shows around the bars is its own background
(`window.background`).

An inline `Toolbar` on iPhone and iPad uses shared glass by default.
Choose `.barButtonStyle(.plain)` for bare actions or `.barButtonStyle(.glass)`
for shared backgrounds. Each toolbar follows its own style. Studio uses
plain actions for its panel tools.

On the Web, `.glass` gives actions a rounded glass background, `.plain`
shows a background on hover, and `.rounded` uses a flat rounded rectangle.
The Web default is `.plain`. A page toolbar looks up `barButtonStyle` along
the same path as its colors. Native page toolbars use their platform's buttons.

```swift
struct NotesPage: View {
    @State private var path: [Int] = []

    var body: some View {
        NavigationStack($path) {
            Text("Notes")
        } destination: { _ in
            Text("Note")
        }
        .barButtonStyle(.rounded)
    }
}
```

There, too, a bar's items take the look the application gives them, written
as a control's is: an action, a setting and a `ToolbarGroup`
say their `background`, their outline's `shape`, `stroke` and `lineWidth` and
the room inside them, `padding` - a button its words' `textColor` and font, a
group the room between its buttons, `spacing` - on the item itself, or in a
style. The look of every action on a bar - a button, a menu, a link or a
picker standing there - is `Style<Button>(.toolbarButton)`, and of every
group `Style<ToolbarGroup>(.toolbarGroup)`; `.toolbarButton(.bottom)` and
`.toolbarGroup(.bottom)` say what changes at the page's foot, standing over
them. The look of every setting on a bar is `Style<Toggle>(.toolbarToggle)`,
refined by `.toolbarToggle(.bottom)`.

Choose the key by the kind of item. Use `.toolbar(.bottom)` to put the
whole declaration at the foot of the page.

| Item | Style at either edge | Override at the bottom |
|---|---|---|
| `Button`, `Menu`, `Link`, `Picker` | `Style<Button>(.toolbarButton)` | `Style<Button>(.toolbarButton(.bottom))` |
| `Toggle` | `Style<Toggle>(.toolbarToggle)` | `Style<Toggle>(.toolbarToggle(.bottom))` |
| `ToolbarGroup` | `Style<ToolbarGroup>(.toolbarGroup)` | `Style<ToolbarGroup>(.toolbarGroup(.bottom))` |
| `Text` | `Style<Text>(.toolbarText)` | `Style<Text>(.toolbarText(.bottom))` |
| `Label` | `Style<Label>(.toolbarLabel)` | `Style<Label>(.toolbarLabel(.bottom))` |

A `Spacer` allocates room and a `SearchField` searches. Neither has a style
role.

Give plain text and labels with an icon separate styles. Each role applies
to both edges. A style for one edge overrides only the properties it sets.
In this example, a bottom label keeps its blue color. Values written on
the item itself take precedence. Native bars can keep their platform look.

```swift
let statusStyles = StyleSheet {
    Style<Text>(.toolbarText).textColor(.gray)
    Style<Text>(.toolbarText(.bottom)).font(.weight(.regular))
    Style<Label>(.toolbarLabel).textColor(.blue)
    Style<Label>(.toolbarLabel(.bottom)).font(.weight(.semibold))
}
```

Use these roles for toolbar content. In page content a `Label` composes
an image and text. Set its font or color directly there.
A page's style for its buttons or
toggles never reaches a bar; an item asking for a key of its own kind -
`Button`'s for a button or a menu, `Link`'s for a link, `Toggle`'s for a
setting - wears that style in the role's place, said before its place or
after. `barGroupSpacing`, beside
`barButtonStyle`, is the room between the bar's groups. What an item says stands
over the `barButtonStyle`, and what it leaves unsaid stays as that look has it.
Its control states follow the pointer over it - a group's too - and a button's
the press; a setting has `.on` and `.off`. The groups' look dresses every
group on the bar - an item standing alone stands in a group of its own - and
the bar's own buttons - the way back, the sidebar's toggle, More - stand as an
item alone does, in the groups' box under the actions' look at their bar's
edge. Native bars keep their platform's look:

```swift
@MainActor
enum BarStyles {
    static var sheet: StyleSheet {
        StyleSheet {
            Style<ToolbarGroup>(.toolbarGroup)
                .background(.white)
                .shape(.roundedRectangle(12))
                .stroke(.gray)
                .lineWidth(1)
                .padding(3)
                .spacing(2)
                .controlState(.hovered) { $0.stroke(.cornflowerBlue) }

            Style<Button>(.toolbarButton)
                .font(.weight(.semibold))
                .shape(.roundedRectangle(9))
                .padding(horizontal: 12, vertical: 0)
                .controlState(.hovered) { $0.background(Color(hex: 0xEEF1F4)) }
                .controlState(.pressed) { $0.background(Color(hex: 0xDDE3E8)) }
        }
    }
}

struct InboxPage: View {
    var body: some View {
        Text("Inbox")
            .toolbar {
                ToolbarGroup {
                    Button("Archive") {}
                    Button("Move") {}
                }
                Button("Sign out") {}
                    .stroke(.gray)
                    .controlState(.hovered) { $0.stroke(.firebrick) }
            }
    }
}
```

The pointer over a bar's button or toggle and a press on it are the states its
style follows, as a page's button's are. A `ToolbarGroup` is a
`BarItemElement`, which says its `background`; an extension's own action or
setting is a `BarButtonElement`, which is pressed besides.

## A view at the foot

An inset stands a view along an edge of a page's content - a message's field and its Send button at the foot, a line of
what the page holds under its bar:

```swift
import StateUI

struct Message {
    let id: Int
    let words: String
}

struct Conversation: View {
    @State private var messages = [Message(id: 0, words: "Hello")]
    @State private var draft = ""

    var body: some View {
        ScrollView {
            VStack {
                ForEach(messages, id: \.id) { message in
                    Text(message.words)
                }
            }
            .spacing(8)
        }
        .ignoresSafeArea(.all)
        .safeAreaInset(edge: .bottom) {
            HStack {
                TextEditor($draft)
                    .growsWithText(true)
                Button("Send") {
                    messages.append(Message(id: messages.count, words: draft))
                    draft = ""
                }
            }
            .spacing(8)
            .padding(12)
        }
        .pageTitle("Conversation")
    }
}
```

The inset is as tall as it lays out, so it grows with the field's lines, and it stands on the keyboard while one shows.
The content's safe area ends above it: a view stands clear of it, and a scroller let under it scrolls its rows under it,
the last one stopping clear. A scroller at its end stays at its end as the inset grows or the keyboard rises, so the last
message stays in sight; one elsewhere stays where it is.
[Insets and scroll edges](layout.md#insets-and-scroll-edges) says the rest: every edge, several insets at once, and how
rows show as they pass under one.

## A toolbar in content

`.toolbar { }` says a page's actions, which the platform stands on the page's
own bars. A `Toolbar` is the same bar as a view: it stands where it is written,
as wide as its room, and holds what a page's bar holds - a button, a toggle, a
menu, words, room, a group of them, an action behind More:

```swift
import StateUI

struct ShoppingList: View {
    @State private var list = "Milk, eggs"
    @State private var locked = false

    var body: some View {
        VStack {
            Toolbar {
                Button("Add bread") { list += ", bread" }
                    .isEnabled(!locked)
                    .placement(at: .start)
                Toggle("Lock", isOn: $locked)
                Button("Clear") { list = "" }
                    .placement(at: .overflow)
                    .role(.destructive)
            }
            Text(list)
        }
    }
}
```

An item is placed as on a page's bar: `.placement(at: .start)` at the bar's
start, the rest at its end, `.overflow` behind More. Each platform shows it
with its own bar, and the items wear the styles of a bar at a page's foot -
`.toolbarButton`, `.toolbarToggle` and `.toolbarGroup`, refined by their
`(.bottom)` - so a look written once dresses both.

For a toolbar in content, choose the button style on the toolbar itself.

```swift
struct EditingTools: View {
    @State private var draft = ""

    var body: some View {
        Toolbar { Button("Clear") { draft = "" } }
            .barButtonStyle(.plain)
    }
}
```

The bar's own look is said on it as on a stack's bar - `.barBackground(_:)`,
`.barForegroundColor(_:)`, `.barButtonStyle(_:)`, `.barGroupSpacing(_:)` - or
once for every toolbar in a `Style<Toolbar>`. Unsaid, it stands on what is
under it, or on the `.background` it is given as any view; given both, the
bar's ground stands. Holding nothing - its items behind a condition that is
false - it stands not shown, as a view hidden: it takes no room, and what
stood under it closes up. A `SearchField` in it is a bar's search
([a search on a bar](#a-search-on-a-bar)), standing among its items.

### Check one appearance

Member support can be partial. Check a specific case when the result
matters. A partial record with no confirmed cases answers false. Inline
UIKit toolbars support plain and shared glass. Rounded buttons use the
standard appearance there. A capability check cannot guarantee that an
individual action such as requesting focus will succeed.

```swift
struct PanelTools: View {
    @Environment(\.device) private var device

    var body: some View {
        let plain = device.honors(BarElementContract.barButtonStyle, on: ToolbarContract.self, value: .plain)
        Toolbar { Button("Save") {} }.barButtonStyle(plain ? .plain : .automatic)
    }
}
```

### Reuse commands in a panel

A helper returns the same builder content as its caller. Use `@MenuBuilder`
for entries, `@ToolbarGroupBuilder` for items in one group and `@ToolbarBuilder`
for whole groups. An empty fragment contributes nothing. Menus omit leading, trailing
and repeated separators after combining the entries.

```swift
struct PanelCommands: View {
    @State private var snap = false
    @State private var status = "Ready"

    @MenuBuilder private func settings() -> MenuEntries {
        Toggle("Snap", isOn: $snap)
    }

    @ToolbarGroupBuilder private func tools() -> ToolbarGroupContent {
        Button("Save") { status = "Saved" }
    }

    @ToolbarBuilder private func actions() -> ToolbarContent {
        ToolbarGroup { tools() }
        Menu("View") { settings() }
        Button("Reset") { snap = false }.placement(at: .overflow)
    }

    var body: some View {
        VStack {
            Toolbar { actions() }
            Text(snap ? "Snap on" : "Snap off")
        }
        .toolbar(.bottom) { Text(status) }
    }
}
```

On UIKit, the bottom bar belongs to the page. A panel owns its inline
`Toolbar`. In [Studio](../../apps/Studio/Sources/Workspace/DeskTools.swift)
the panel chooses its own commands and reuses the file actions in the Save
button and in the panel menu. A toolbar group cannot contain another group.

## Menu bars and context menus

A page's menus are declared like its actions, with `.menuBar { }` on the
page's view, and stand on the desktop menu bar while the page is shown. A
`MenuBarBuilder` collects the bar's menus and a `MenuBuilder` each menu's
entries, its `MenuEntries` - what a menu, a context menu and a button's menu
hold:

```swift
struct RecentFile: Identifiable {
    let id: String
    let name: String
}

@State private var hasChanges = false
let recent = [RecentFile(id: "notes", name: "Notes.txt")]
func save() async throws {}
func open(_ file: RecentFile) {}

VStack { … }
    .menuBar {
        Menu("File") {
            Button("Save", policy: .ignoreWhileRunning) { try await save() }
                .id("save")
                .isEnabled(hasChanges)
            Menu("Recent") {
                recent.map { file in
                    Button(file.name) { open(file) }
                        .id(file.id)
                }
            }
        }
        .joins(.file)
    }
```

A window's page and an arrangement declare menus for every page shown in
them. A menu with the `.id` of one declared further out joins it: its
entries stand after that menu's as a section of their own, after a line, and
an entry with the `.id` of an entry there stands in that entry's place while
its page is shown - a window's disabled Save becomes the document page's own,
and the window's comes back as the page goes. Other menus follow the ones
declared further out, before the platform's Window and Help; `order` moves a
declaration's menus and sections earlier or later, lower first. Identities
compare by their Hashable values: equal values join even when their descriptions
differ, and equal descriptions do not join unequal values.

```swift
struct Library: View { var body: some View { Text("Library") } }
struct Welcome: View { var body: some View { Text("Welcome") } }

@State private var sidebar = true

SidebarView {
    Library()
} detail: {
    Welcome()
}
.showsSidebar($sidebar)
.menuBar {
    Menu("File") {
        Button("Save") {}
            .id("save")
            .isEnabled(false)
    }
    .joins(.file)
}
```

The platform's own menus are joined by `.joins(_:)`, never by caption; `.id`
is a menu's identity among the application's own and joins none of the
platform's. `.joins(.file)` - a `StandardMenu`: `edit`, `view`, `window`, `help` - puts a menu's
entries into AppKit's File menu and UIKit's `.file` menu after the platform's
own, whatever the menu is called, so "Plik" joins it too. On WinUI it is an
ordinary menu of the application's; on GTK, a submenu of the header bar's main
menu. An Edit menu holds the platform's own entries on every host that shows
it: AppKit's and iPadOS's Edit menu, and on WinUI, GTK and the Web the same
entries StateUI keeps - Undo, Redo, Cut, Copy, Paste, Delete and Select All,
in the system's language, acting on the field the user typed into though the
menu took the focus - with the page's entries after them. Android keeps no menu bar: a page's menus stand behind its stack's
bar's overflow, each a submenu after the actions. An iPhone shows no menu
bar. `Menu` holds only `Button`, `Link`, `Toggle`, `Picker`, `Text`,
`Menu` and `Separator`, and a menu bar only `Menu`: anything else does not
compile. A
`Button` written in a menu is the menu's command: its words and being enabled,
each from a state too - `Button($title) { save() }.isEnabled($canSave)` - its picture,
its shortcut and its handlers go with it, and `.role(.destructive)` stays
destructive. The command needs words. A width, font or window role has no
effect here.

Inside a menu, a `Button` with additional actions becomes a submenu. Its first
entry runs the button's own action. The `.menu` entries follow, then the
`.contextMenu` entries. The order of the modifiers makes no difference.
Separators appear only between nonempty groups. When no additional entries
are visible, the button stays a single command.

```swift
@State var result = ""
Menu("File") {
    Button("Export") { result = "Exported" }
        .menu { Button("PDF") { result = "PDF" } }
        .contextMenu { Button("Pin") { result = "Pinned" } }
}
```

Use a nested `Menu` when the parent has no action of its own. A `Menu` can
appear inside any view's context menu. It cannot itself have a separate
context menu. The shared `View.contextMenu` modifier on a `Menu` reports
`.unsupportedContext` and leaves the original entries intact. After
`.placement`, a `Menu` has no `contextMenu` modifier.

A list of submenus, `[Menu]`, stands as written. An entry or a line shown from a state,
`.isVisible($offersRemove)`, comes and goes with the state, the menu described
again alone; beside an entry with no id the others are matched by their
place, as beside an `if`. An entry's `.onCreated` and `.onDestroying` run as
it comes and goes so - each time the state hides it and shows it again -
where a view among views, hidden, stays and hears neither. A submenu takes
its words, from a state too, a picture - `Menu("Move") { … }.icon(.move)`,
shown where the platform's menus draw pictures - and being enabled from a
state; a menu on the menu bar shows its words alone. A `Link` written in a
menu or on a bar is the command opening its address -
`Link("Documentation", address: "https://www.swift.org/documentation")` - in
the application the system gives it, as a link on a page does; an address from
a state is the one the state holds when it is chosen.
A `Picker` written on a bar is a button saying the value it holds - its
placeholder while it holds none, else its name for assistive technology - whose
menu offers the values as one group, the held one checked: a choice there
writes the selection, and the button says the new value at once, as it does
when the program writes it. Its form and the look of its words are left out
there, said by name. `Picker([50, 100, 200], selection: $zoom) {
"\($0)%" }` on a page's bar says "100%" and offers the three.

### A search on a bar

A `SearchField` stands on the bar it is written on, on every platform; how it
stands there is the platform's:

| Platform | On the top bar | At the page's foot, and in a `Toolbar` |
|---|---|---|
| Mac | the toolbar's own search item, at its end | a field in the free room, else a magnifier |
| iPhone | under the title, or a magnifier | at the foot the system's own; in a `Toolbar` a field in the free room, else a magnifier |
| iPad | the navigation bar's own search | a field in the free room, else a magnifier |
| Android | a magnifier opening the field across the bar | the same |
| Windows | the box in the middle of the title bar | a box in the free room, else a magnifier |
| GNOME | a magnifier revealing a search bar beneath the header bar | an entry in the free room, else a magnifier |
| Web | a field at the bar's end, else a magnifier | a field in the free room, else a magnifier |

A field in the free room parts the items as they are written: those before it
stand before it, those after it after. The magnifier opens the field across
the whole bar, holding the keyboard, until it lets the keyboard go holding no
words. `.collapses(_:)` takes a `SearchCollapse`: `.always` stands the
magnifier however wide the bar, `.automatic`, the default, does as the table
says:

```swift
@State private var query = ""

Text("Results for \(query)")
    .toolbar(.bottom) {
        SearchField($query)
            .placeholder("Search notes")
            .collapses(.always)
        Button("Add") { query = "new" }
    }
```

`.searchEdge` answers one of the two edges, `.top` or `.bottom`, by the device
the application runs on, never by its window's width. Everything written in
its block stands on that bar. To choose by a rule of your own, write the
edge: `.toolbar(device.info.formFactor == .phone ? .bottom : .top) { … }`.
Items whose edge changes while the page is shown are made anew on the other bar:
what they show stays on their states, and a search gives up the keyboard.

What the user types lands on the state, and the program's words stand in the
field; neither describes the page again, so a page reading the query is
described as the query changes and nothing else is. A page holds one search
on its two bars, the top bar's where both have one, and a `Toolbar` one of its
own; another is left out, said once, and no `ToolbarGroup` takes one. Its
text, placeholder, being
enabled, submit and name for automation are a bar's search's; its look and
clear button are left out there, said by name, and typing heard by
`.onTextChanged` keeps it off the bar: hear it through its state. Off a bar
`.collapses` is left out, said once.

A menu bar stands only while something declares a menu. On WinUI a window
shows its menu bar, and on GTK its page's header bar its main menu, while that
page, or an arrangement around it, declares a menu, and none at all otherwise;
macOS and iPadOS always keep the platform's own menus, which a declared menu
joins. So declare a menu where its entries act - File on the page that saves -
and around every page only what every page offers: a menu declared on the
window's page stands over every page, even where it holds nothing the page
can do.

The same item vocabulary can be attached to any view as a context menu:

```swift
struct Document {
    var title: String
}

let document = Document(title: "Plans")
func duplicate(_ document: Document) {}
func delete(_ document: Document) {}

Text(document.title)
    .contextMenu {
        Button("Duplicate") { duplicate(document) }
        Separator()
        Button("Delete") { delete(document) }
            .role(.destructive)
    }
```

A disabled view's context menu holds nothing that can act. How it answers the
user's asking for it is the platform's: on a Mac and on the Web it opens with
every entry dimmed, as macOS opens the menu of any disabled control; on iOS,
Android, Windows and GNOME asking for it opens nothing.

A `Separator` between entries is the menu's own line - in a menu, a submenu,
a context menu and a button's menu alike - parting the entries before it from
the ones after. Like any entry it wants an `.id` where the entries before it
come and go. Nothing else written on it reaches a menu: the platform draws a
menu's line, so a margin or a handler has nothing to stand on, and StateUI
says once that it was left out.

A setting written in a menu is a `Toggle`, the same one a page shows: the
menu's entry for it shows the platform's check as its `isOn` says, and given a
binding, choosing it turns the state over - written once, before
`.onToggled` hears it:

```swift
struct Page: View {
    @State private var showsRuler = false

    var body: some View {
        Text("Draft")
            .contextMenu {
                Toggle("Show Ruler", isOn: $showsRuler)
            }
    }
}
```

`.onToggled` hears each turn with the way it turned to. A form or a tint
written on the toggle is the page's and is left out of a menu, said by name;
a handle or a gesture keeps it out of the menu, said so too. Its label's picture,
and the one `.offIcon(_:)` says for off, stand beside its words where the platform's
menus draw pictures, and its `.keyboardShortcut` beside them too.
A `Button` acts: it shows no check, and choosing it runs its action.

A choice written in a menu is a `Picker`, the same one a page shows: its
options stand in the menu as a group of their own - no submenu, and the words
heading their section only where a `Text` is written before them - the
selected one checked as the platform marks a choice of one, none while
nothing is selected, and a picker of no options stands as nothing. Choosing
another option writes it through the binding once, before
`.onSelectionChanged` hears it; choosing the checked one again says nothing,
and a row the menu showed before its options moved chooses nothing. Two
pickers written one after the other are parted by the `Separator` written
between them, and a choice in a submenu is written in its `Menu`:

```swift
enum Sort: CaseIterable { case name, date }

struct Files: View {
    @State private var sort = Sort.name

    var body: some View {
        Text("Files")
            .contextMenu {
                Menu("Sort By") {
                    Picker(Sort.allCases, selection: $sort)
                }
            }
    }
}
```

Its form, its placeholder and its look are the page's, left out of a menu and
said by name.

Words written in a menu are a `Text`, the heading of the section it starts:
a line parts it from the entries before, the entries after it to the next
line are its own, and a heading over nothing stands as nothing. A Mac, GNOME,
the Web and an iPhone's or an iPad's context and button menus show the words
over their section; the iPad's menu bar, Android and Windows, which head no
section there, show the line alone, and Android and Windows say once that the
words were left out. A `Text` in a menu keeps its words, from a state too,
and leaves its look out by name.

On an item of an `ItemsView` the context menu is the item's actions, declared
once: a platform that swipes a list's items - UIKit - offers its items the
user can choose as the item's swipe actions too, a destructive one in its
destructive style; every platform offers the menu itself.

Menu and toolbar structures are reconciled by identity like other ordered
children. A platform without that surface may omit its presentation; never put
the only route to an essential action behind a context menu. Consult
[Platform contract](../platform-contract.md) for verified support.
