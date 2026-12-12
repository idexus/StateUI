# Workspace layout values

`SplitLayout<Item>` records the regions, groups and open tabs in a workspace.
It is a Swift value. A copy can be edited independently. The application's
`SplitItem` identifies a resource, such as a file, and supplies its domain.
An opening has its own `SplitTabID`, so opening the same file twice creates
two tabs. Moving a tab preserves its ID and its application value. Every
member, each in use, stands in
[Split views and workspaces, member by member](split-view-and-workspace-api.md).

## Declare a tree

Use `SplitGroups` to describe a region's tree. A group can start empty. A row
or column has at least two children. Children stay in logical reading order.
When every item belongs to the same domain, `SplitItem` supplies
`SplitDefaultDomain` and the layout creates a single region.

```swift
enum Note: String, SplitItem { case readme, todo }

let layout = SplitLayout<Note>(.columns(
    .group([.readme, .todo]),
    .group([]).size(.proportional(2), minimum: 120)
))
```

Use `SplitRegions` for a workspace that accepts different kinds of content.
A region has a unique key, a title and an accepted domain. `rows` and
`columns` can combine regions as well as groups. `size` records the child's
length and limits along the parent's axis. The first tab in each group is
initially selected. A region can contain several groups of its domain.
Preset declarations require unique region keys, matching item domains and
finite lengths with consistent bounds. A malformed preset fails a
precondition at the offending declaration path.

```swift
enum StudioDomain: Hashable { case document, tool }

enum StudioItem: SplitItem {
    case readme, todo, files, tasks

    var splitDomain: StudioDomain {
        switch self {
        case .readme, .todo: .document
        case .files, .tasks: .tool
        }
    }
}

func organizeStudio() throws -> SplitLayout<StudioItem> {
    var layout = SplitLayout<StudioItem>(regions: .columns(
        .rows(
            .region("editors", title: "Editors", accepting: .document,
                    content: .group([.readme, .todo])),
            .region("bottom", title: "Bottom", accepting: .tool,
                    content: .group([.tasks]))
        ),
        .region("side", title: "Side", accepting: .tool,
                content: .group([.files]))
    ))
    guard let bottom = layout.region(named: "bottom"), let side = layout.region(named: "side"),
          let source = layout.groups(in: bottom).first, let target = layout.groups(in: side).first,
          let tasks = layout.selected(in: source) else { return layout }

    try layout.move(.tab(tasks), to: .group(target))
    return layout
}
```

Moving Tasks into the side group appends the existing tab and selects it. The
bottom region retains an empty group. Moving Tasks into the editors region
throws `SplitEditError.incompatibleDomain` and preserves the entire layout. An
edit that would nest a region's groups more than 64 levels deep throws
`.tooDeep`, so every layout the edits make can be kept and taken back.

## Present a layout

`SplitWorkspace` shows a layout. Each group is a panel: its tabs' titles
along the top and the selected tab's content below them. Its closure
describes each opening as a `SplitTab`: the title on the tab and the content
it presents. `panelShape` sets every panel's outline, `dividerThickness` the
room between neighboring panels - 8 unless set, a style's for every workspace,
or a binding's the host follows, as on a `SplitView` (`DividedElement`) -
`headerSpacing` the room between each panel's header and
its content - none unless set, a style's for every workspace, or a binding's,
which the host follows without describing a panel again - `dividerStyle` a
standard look of the dividers and `divider` a drawing of your own inside each,
as on a `SplitView`. `SplitWorkspaceProperties`
holds what a style of a workspace may set: its header spacing.

```swift
enum Note: String, SplitItem { case readme, todo }

struct Notes: View {
    @State private var layout = SplitLayout<Note>(.columns(.group([.readme]), .group([.todo])))

    var body: some View {
        SplitWorkspace($layout) { tab in
            SplitTab(tab.item.rawValue) { Text(tab.item.rawValue) }
        }
        .panelShape(.roundedRectangle(12))
        .headerSpacing(4)
        .dividerThickness(8)
    }
}
```

Moving a divider resizes only the two panels beside it. The workspace
records the new sizes in the layout when the user lets go, with one write;
a cancelled drag writes nothing. A tab's content is made the first time the
tab is selected and is kept while the tab stays open, so an editor keeps its
text, selection and scroll position when another tab covers it.

## Tabs, tools and empty panels

Each panel's header shows its tabs from the start and the panel's own tools
and `…` menu at the end. Tapping a tab selects it. `icon` puts a picture
beside a tab's title; the title stays its name to assistive technology.
`panelToolbar` describes the controls a panel shows, given its
`SplitGroupContext`: the group, its region and domain, and its selected tab.
It takes what a page's bar takes - a button, a link, a menu, a toggle, words, room
(`ToolbarBuilder`) - each standing in the header as written; a separator or
any other view does not compile there. A toggle saying no form stands there as
a toolbar's setting does, a button that stays pressed while it is on; one
written `.kind(.switch)` or `.checkbox` stays so.
A control acts on the panel where it stands, and its `.id` is its own within
that panel. `emptyPanel` describes what a panel with no tabs shows. Where the
tabs do not all fit their header, one button stands in their place, showing
the selected tab and choosing among every tab; where that button finds no
room either, the `…` menu lists the tabs. The `…` menu lists the panel's
tools too, as their overflow: a button its command, a button holding a menu
a submenu under its words - its own action first, a line, then its menu - and
a toggle a checked entry, checked as its state stands: choosing it turns the
state, and the toggle in the header follows - and a link its command opening
its address. The `…`
reads in sections, a line between two: the tabs where it lists them, the
panel's tools, then its own commands - splitting the panel to the right or
down; opening the tab or the panel apart and moving them to another panel;
closing the tab or the panel - each command with the picture of what it does
(`.splitRight`, `.splitDown`, `.newWindow`, `.move`, `.close`) where the
platform's menus draw pictures, and each tab with its own. The `…` button, the picker of a narrow room, the
button of a panel's tabs and every button a panel's
tools hold that asks for no look of its own are plain on every platform - no
frame, no background at rest, a faint one under the pointer, their words and
glyphs in the platform's words color (`Color.text`) - and the `…`, the
picker and the tools stand their glyphs in 15-point squares (`iconSize`), so a
panel's tools are one size on every platform: the style every button of
the application wears does not reach them, and a style filed under
`.panelMenu`, `.panelPicker` or `.panelTool` stands over their look,
changing only what it writes. A tool written `.style(.platform)` keeps the
platform's own button; the button of a panel's tabs answers to
`.panelTabPicker`, its words in the shown tab's font - the one
`.panelSelectedTabTitle` gives - and its picture as large as the tabs'
pictures (`.panelTabIcon`), unless its own style writes them.

```swift
@MainActor
func panelButtons() -> StyleSheet {
    StyleSheet {
        Style<Button>(.panelMenu).textColor(.white).background(.purple)
        Style<Button>(.panelPicker).textColor(.white).background(.purple)
        Style<Button>(.panelTool).textColor(.white).background(.purple)
        Style<Button>(.panelTabPicker).textColor(.white).background(.purple)
    }
}
```

A panel and its tabs wear styles of their own keys, so the application's
look reaches them only where it asks to: `.panel`, a `Surface`, is the panel's
ground and edge; `.panelHeader`, a `Surface` too, is the ground under the
panel's header while its content runs under it - the panel's own ground until
a style is filed under it, a blur for rows passing under, say; each tab is a `Stack` - `.panelTab`, or `.panelSelectedTab`
for the tab its panel shows - holding its picture, an `Image` of
`.panelTabIcon`, and its title, a `Text` of `.panelTabTitle` or
`.panelSelectedTabTitle`. A key the application files no style under keeps
the library's: a panel on a quiet ground of each theme with a thin edge, the shown tab on a faint
rounded ground and its title bolder, every other title dimmed. The
application's unkeyed `Style<Text>()` or `Style<Stack>()` never reaches a
tab. A style filed under a key stands over the library's for it, changing
only what it writes.

```swift
@MainActor
func panelLook() -> StyleSheet {
    StyleSheet {
        Style<Surface>(.panel).background(.white).stroke(.lightGray).lineWidth(1)
        Style<Stack>(.panelTab).padding(horizontal: 10, vertical: 4).background(.transparent)
        Style<Stack>(.panelSelectedTab).padding(horizontal: 10, vertical: 4).background(.purple).shape(.capsule)
        Style<Text>(.panelTabTitle).font(.size(13)).textColor(.gray)
        Style<Text>(.panelSelectedTabTitle).font(.size(13).weight(.semibold)).textColor(.white)
        Style<Image>(.panelTabIcon).width(14).height(14)
    }
}
```

```swift
enum Pane: Hashable { case document, tool }

enum Part: SplitItem {
    case note(String), clock

    var splitDomain: Pane {
        switch self {
        case .note: .document
        case .clock: .tool
        }
    }

    var title: String {
        switch self {
        case .note(let name): name
        case .clock: "Clock"
        }
    }
}

struct Studio: View {
    @State private var layout = SplitLayout<Part>(regions: .columns(
        .region("notes", title: "Notes", accepting: .document, content: .group([.note("README.md")])),
        .region("tools", title: "Tools", accepting: .tool, content: .group([.clock]))
    ))

    var body: some View {
        SplitWorkspace($layout) { tab in
            let described = SplitTab(tab.item.title) { Text(tab.item.title) }
            return tab.item == .clock ? described.icon(.clock) : described
        }
        .panelToolbar { group in
            if group.domain == .tool {
                Button("Add Clock") { try layout.open(.clock, at: .group(group.id)) }
            }
        }
        .emptyPanel { group in
            Text(group.domain == .document ? "No notes open" : "No tools open")
        }
    }
}
```

The hand can carry a tab to another panel, by the platform's own drag and
drop: the tab's picture follows the pointer or the finger - on a touch screen
after a long press. Over a header it goes before the
tab under it, over a panel's middle it joins that panel, near a panel's edge
it splits the panel there, and over a divider between two panels of one
region it stands between them; a divider between regions takes no drop, and
the panel edges beside it do. A carried group header takes the whole group;
where one button stands for a panel's tabs, it carries the tab it shows. While the
hand carries, the panel the tab would stand in is lit; the workspace works
it out with the same `move` the drop makes, so a destination its region
refuses, such as a tool over the notes, lights nothing and changes nothing.
Letting go makes the move with one write.

## Content under its header

A panel's header stands over the top of its content as a page's bar stands
over a page. Content saying nothing stands below the header. A tab's content
ignoring the top of its safe area runs from the panel's top under the
header, and the scroller it holds keeps its first row clear of it, so the
rows pass under the header as they scroll. A list fills its panel from a
grid's one cell. Under the header then stands its ground, the `.panelHeader`
style's - the panel's own ground until a style is filed under it - and, while
rows pass under it, a line at its foot in the panel's outline color.

```swift
enum Shelf: String, SplitItem { case files, note }

struct ShelfPage: View {
    @State private var layout = SplitLayout<Shelf>(.columns(.group([.files]), .group([.note])))

    var body: some View {
        SplitWorkspace($layout) { tab in
            SplitTab(tab.item == .files ? "Files" : "Note") {
                Grid {
                    ItemsView(1..<61) { Text("File \($0).md").padding(horizontal: 12, vertical: 8) }
                }
                .ignoresSafeArea(.top)
            }
        }
    }
}
```

The header's ground is the panel's own until a style says otherwise, so a
panel whose `.panel` style fills it with a see-through color or a material
shows its rows through the header as they pass under it. A
`Style<Surface>(.panelHeader)` that fills it with a solid color, or with a
material the platform blurs, keeps the header's words apart from the rows.

## Turn and maximize

A layout can arrange the same openings twice: once for a workspace wider than
tall, once for one taller than wide. `SplitLayout(openings:landscape:portrait:)`
opens each item once, by the key its `SplitInitialTab` gives it, and each
`SplitArrangement` places the keys it wants in its own groups. An arrangement
may leave an opening out; it stays open and `move` can place it there later.
The workspace shows the arrangement its room calls for - the layout's
`variant`, a `SplitVariant` - and keeps every tab's content, editor and
selection through the turn. An on-screen keyboard is no part of the room: a
tap into a field turns nothing. A region key names the same region in both
arrangements.

`maximize` fills a panel's scope with it: the nearest region or branch marked
`.maximizationScope()`, or the whole workspace where nothing is marked.
Everything outside that scope stays as it is. `restore` returns the panel to
its place, and `isMaximized` says which state a panel or its selected tab is
in. A maximized tab stays maximized through a turn where the other
arrangement selects it under the same scope. While a panel is maximized,
Escape returns it - the one holding the active panel first - and the view
holding the keyboard keeps it; with nothing maximized, Escape stays the
fields'. A screen reader hears each tab's title, whether it is the one shown
and its place among its panel's tabs, and each header's panel by its region
and the tab it shows.

```swift
enum Pane: Hashable { case document, tool }

enum Part: SplitItem {
    case note, clock, alerts

    var splitDomain: Pane { self == .note ? .document : .tool }
    var title: String {
        switch self {
        case .note: "README.md"
        case .clock: "Clock"
        case .alerts: "Alerts"
        }
    }
}

struct Studio: View {
    @State private var layout = SplitLayout<Part>(
        openings: [.init("note", .note), .init("clock", .clock), .init("alerts", .alerts)],
        landscape: .columns(
            .region("notes", title: "Notes", accepting: .document, content: .group(["note"])),
            .region("tools", title: "Tools", accepting: .tool, content: .group(["clock", "alerts"]))
                .size(.automatic, minimum: 160, maximum: 280)
                .maximizationScope()
        ),
        portrait: .rows(
            .region("notes", title: "Notes", accepting: .document, content: .group(["note"])),
            .region("tools", title: "Tools", accepting: .tool, content: .group(["alerts"]))
                .maximizationScope()
        )
    )

    var body: some View {
        SplitWorkspace($layout) { tab in
            SplitTab(tab.item.title) { Text(tab.item.title) }
        }
        .panelToolbar { group in
            if let tab = group.selected {
                Button(layout.isMaximized(tab.id) ? "Restore" : "Maximize") {
                    if layout.isMaximized(tab.id) { try layout.restore(tab.id) } else { try layout.maximize(tab.id) }
                }
            }
        }
    }
}
```

A workspace too narrow for every panel's minimum shows the active panel alone
and puts a panel choice before its tabs, naming every panel by its region and
the tab it shows; choosing one shows it, empty or not. A wider room shows
every panel again: a narrow room is a way of showing the layout, never an
edit. Each panel's `…` menu can also move its shown tab, or all its tabs, into
another panel of its domain - the same edit as dropping it on that panel's
middle.

An edit moves the panels from where they stand to where it puts them, with
no animation to declare: a maximized panel grows out of its place, a docked
tab travels from its old panel to its new one. A tab shown again appears
where it now stands.

## Close what may close

Each panel's `…` menu closes its tab, or the panel with every tab it holds.
`onCloseRequested` answers each such close - a `SplitCloseRequest` naming the
tab or panel, the tabs it would close and their items - before anything
closes: true closes, false keeps. The answer may wait for the user - ask, as an
editor asks of unsaved words: a close kept without a word reads as one that does
nothing. An answer that comes after the tab moved to another panel, the panel's
tabs changed or a layout read back took its place closes nothing.

```swift
enum Sheet: SplitItem { case draft, notes }

struct Desk: View {
    @Environment(\.window) private var window
    @State private var layout = SplitLayout<Sheet>(.columns(.group([.draft]), .group([.notes])))
    @State private var unsaved: Set<Sheet> = [.draft]

    var body: some View {
        SplitWorkspace($layout) { tab in
            SplitTab(tab.item == .draft ? "Draft" : "Notes") { Text("…") }
        }
        .onCloseRequested { request in
            guard request.items.contains(where: unsaved.contains) else { return true }
            let close = try? await window.confirm(
                "Close without saving?", message: "The changes are lost.", accept: "Close")
            return close == true
        }
    }
}
```

## Open separately

`externalAddress` makes the address that opens a tab's or a panel's items
elsewhere - another window of the application, or another application. Each
panel's `…` menu offers it as Open separately while the address exists. Opening
it leaves the source as it stands: the tab, its number and its unsaved words
stay; what the address opens makes openings of its own. The application hears
the address as any link of its scheme (`onLinkOpened`) and opens a window for
it, or, where no window opens beside the one it has, shows the items there.

```swift
enum Doc: SplitItem { case readme }

struct Studio: View {
    @State private var layout = SplitLayout<Doc>(.group([.readme]))

    var body: some View {
        SplitWorkspace($layout) { tab in SplitTab("README.md") { Text("# Studio") } }
            .externalAddress { selection in selection.single.map { _ in "studio://notes/readme" } }
    }
}
```

`SplitSelection` names the tab or panel pointed at and its tabs in their order;
`single` is the item of a selection of one tab.

A group travels as a `SplitBookmark`. `selection.bookmark(mapping:)` names each
tab by the application's own key for its item and keeps each group's order,
the tab it shows, the size of each group along its branch and the share each
branch leaves unused, never a tab's number. `singleResource` is the key of a bookmark of one tab, an address of
its own; `json` writes the bookmark as text - equal bookmarks one text - for
the application to carry in its address as its scheme spells it, and
`init?(json:)` reads it back from any spelling. The window the address opens
takes it with `open(_:in:resolving:)`: every key is resolved and checked
against the region first, then new tabs stand in place of an empty group or
beside the groups there. A key with no item throws
`SplitEditError.unknownResource`, an item of another domain
`.incompatibleDomain`, a region it would nest too deep `.tooDeep`, and nothing
opens.

```swift
enum Note: String, SplitItem, Codable { case readme, todo }

@MainActor
func notesWindow(opening json: String) -> SplitLayout<Note> {
    var layout = SplitLayout<Note>(.group([]))
    if let mark = SplitBookmark<String>(json: json) {
        try? layout.open(mark, in: layout.regions[0], resolving: Note.init(rawValue:))
    }
    return layout
}
```

## Keep a layout

`SplitLayout` is `Codable` where its item is, and a state keeps it as it keeps
any value: under `@State(sceneKey:)` it comes back with its window, under
`@State(persistentKey:)` with the application, written down as text either
way. Read back, it lands over the layout the state declares today: the window
comes back with the same openings under the same numbers, the same groups,
selections and sizes in each arrangement, and the group last worked in of
each kind of item. A size the user gave a region comes back where today's
declaration holds that region at the length it declared then. An opening
declared under a key and since closed stays closed, even where a newer
declaration names it again. Text that is no layout - broken, or written by a
newer version - leaves the layout declared. No maximization comes back, and
not the arrangement shown: which arrangement shows is the room's. A scene key
holds one value for every window of its scene, so the desk below is the one
window of its scene (`Window(.desk)`); a scene of many windows keeps one
layout per window, by the window's value.

```swift
enum Panel: String, SplitItem, Codable { case intro, guide }

extension SceneKey where Value == SplitLayout<Panel> {
    static var desk: Self { Self("desk") }
}

struct Desk: View {
    @State(sceneKey: .desk) private var layout = SplitLayout<Panel>(.columns(.group([.intro]), .group([.guide])))

    var body: some View {
        SplitWorkspace($layout) { tab in SplitTab(tab.item.rawValue) { Text("…") } }
    }
}
```

A layout read back by the application itself - `JSONDecoder` over text it
kept - lands the same way as it is written into the state holding the
workspace's layout. To put a layout back as it stood, keep a copy and write
it back whole: the copy keeps every number the standing layout gave, so a tab
opened since and closed by the copy gives its number to no other.

```swift
enum Page: String, SplitItem, Codable { case intro, guide }

struct Restorable: View {
    @State private var layout = SplitLayout<Page>(.columns(.group([.intro]), .group([.guide])))
    @State private var kept: SplitLayout<Page>?

    var body: some View {
        SplitWorkspace($layout) { tab in SplitTab(tab.item.rawValue) { Text("…") } }
            .toolbar {
                ToolbarGroup {
                    Button("Keep layout") { kept = layout }
                    Button("Restore layout", action: restore).isEnabled(kept != nil)
                }
            }
    }

    private func restore() {
        if let kept { layout = kept }
    }
}
```

## Address and edit

| Address | What it identifies |
| --- | --- |
| `SplitRegionID` | A fixed region in the workspace. `regions` returns regions in declaration order. `regionTree` returns a `SplitRegionTreeView` snapshot of the regions shown and the branches between them. |
| `SplitNodeID` | A group or branch. `tree(in:)` returns a `SplitTreeView` snapshot with those IDs, each branch's orientation and ordered children. |
| `SplitTabID` | One opening. `tabs(in:)` returns its group's tabs in display order. `openTabs` returns `SplitTabContext` values in opening order. |
| `SplitSource` | A single tab or an entire node. |
| `SplitTarget` | A group and optional insertion tab, a node edge, a region edge, or a boundary identified by its parent and both neighbors. `SplitEdge.start` and `.end` follow reading order. |

An ID belongs to one layout. Independent layouts can assign the same
number to different openings. A live layout never reuses a closed tab's ID.

`open(_:at:)` creates a fresh opening. `split(_:toward:)` creates an empty,
active group beside a group. `move(_:to:)` can reorder tabs, merge one group's
tabs into another, or dock a whole branch at an edge or boundary. A region
edge divides the whole remaining region. A boundary must still have the
specified neighboring children in the specified order. `equalize(_:)` assigns
equal shares to the adjustable children of one branch. `resetSize(_:)`
restores their declarations. Either takes a region's own branch, from
`tree(in:)`, or a branch between regions, from `regionTree`. No edit changes
`regionTree`; each arrangement has its own.

```swift
@MainActor
func resetSizes<Item: SplitItem>(of layout: inout SplitLayout<Item>) {
    var branches: [SplitNodeID] = []
    func betweenRegions(_ tree: SplitRegionTreeView) {
        guard case let .branch(id, _, children) = tree else { return }
        branches.append(id)
        children.forEach(betweenRegions)
    }
    func inRegion(_ tree: SplitTreeView) {
        guard case let .branch(id, _, children) = tree else { return }
        branches.append(id)
        children.forEach(inRegion)
    }
    betweenRegions(layout.regionTree)
    layout.regions.compactMap(layout.tree(in:)).forEach(inRegion)
    var edited = layout
    for branch in branches { try? edited.resetSize(branch) }
    if edited.revision != layout.revision { layout = edited }
}
```

`select(_:)` activates the selected tab's group. `activate(_:)` also accepts
empty groups. The keyboard's focus coming into a panel's content activates
its group too, so a narrow room shows the panel being typed in. `activeGroup(for:)` remembers the last active group in each
domain. Closing the selected tab selects its successor, or its predecessor
when it was last. Closing a subtree closes its openings together. A branch
with one surviving child gives that child its slot and preserves its ID.

A successful operation advances `revision` once. A rejected edit or a move
to the same position preserves the revision, selections and ID allocator.
Swift can call a property's setter when a mutating call on that property
returns or throws. In an application handler, edit a local value first and
publish only a changed revision. A thrown error discards the local copy.

```swift
@MainActor
func moveTab<Item: SplitItem>(_ tab: SplitTabID, to group: SplitNodeID,
                              in binding: Binding<SplitLayout<Item>>) throws {
    var next = binding.wrappedValue
    let before = next.revision
    try next.move(.tab(tab), to: .group(group))
    if next.revision != before { binding.wrappedValue = next }
}
```
