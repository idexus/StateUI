# Split views and workspaces, member by member

Every type, modifier, member and event an application or a style writes with
`SplitView` and `SplitWorkspace`, each shown in use. [Layout](layout.md#split-views)
tells how a split view behaves and [Workspace layout values](workspace-layout.md)
how a workspace's tree is declared, edited and kept; this page is the catalog.
What a host reports of the user's hand and of the room - a resize, a carried
tab, a focused panel - lands in the layout or the sizes by itself; those members
stand on the [control pages](#contracts).

## SplitView

| Member | What it does |
| --- | --- |
| `SplitView(_:)` | An empty split along an `Orientation`: `.horizontal` side by side in reading order, `.vertical` one above the next. |
| `SplitView(_:content:)` | A split of the views the builder describes, in their logical order; the sizes the user gives are its own. |
| `SplitView(_:_:content:)` | The same, showing the sizes a `SplitViewLayout` state holds and writing into it those the user gives. |
| `.splitLength(_:)` | A panel's declared length - `.fill`, `.proportional(n)`, `.automatic`, `.fixed(points)` - or a state of one. A panel takes one share unless told otherwise. |
| `.dividerThickness(_:)` | The room each divider takes, or a state the host follows as it moves, describing no panel again. |
| `.dividerStyle(_:)` | A standard look of every divider, a `SplitDividerStyle`. |
| `.divider(_:)` | A drawing of the split's own inside each divider, handed a `SplitDividerContext`. |

```swift
@State var sizes = SplitViewLayout()
@State var editorLength = GridLength.proportional(2)
@State var thickness = 8.0

let empty = SplitView(.horizontal).dividerStyle(.line)
let comparison = SplitView(.vertical) {
    Text("Original").splitLength(.fixed(120))
    Text("Working copy").splitLength($editorLength)
    Text("Notes").splitLength(.fill)
}
.dividerThickness($thickness)
let kept = SplitView(.horizontal, layout: $sizes) {
    Text("Source").id("source")
    Text("Preview").id("preview").splitLength(.automatic)
}
.dividerStyle(.dots)
```

A divider takes 6 unless set - the dots' 4, 6 on a phone or a tablet.
`SplitDividerStyle` is `.line`, the platform's own line, always shown;
`.capsule`, a short capsule across the divider's middle; or `.dots`, three
small dots there - those two shown on every divider while the pointer moves over
the split. Each turns the accent under the pointer, while the user drags it and
where a carried tab would land. A `.divider { … }` drawing stands over any look,
centered and clipped to the divider's thickness, while the split keeps the
divider's input, focus and accessibility; it reads the divider's state from its
`SplitDividerContext`:

| Member | What it says |
| --- | --- |
| `orientation` | The direction the divider itself runs: a horizontal split has vertical dividers. |
| `isAdjustable` | Whether the panels beside it can trade any room. |
| `isHovered`, `isFocused` | The pointer stands over it; it has the keyboard's focus. |
| `isResizing` | The user is resizing the panels beside it. |
| `isRevealed` | The split is showing its divider hints. |
| `isDropTarget` | A carried workspace tab or panel would land here. |

```swift
let drawn = SplitView(.horizontal) {
    Text("Files")
    Text("Editor")
}
.dividerThickness(10)
.divider { divider in
    Capsule()
        .fill(divider.isResizing || divider.isDropTarget ? Color.green : divider.isHovered || divider.isFocused ? .orange : .gray)
        .width(divider.orientation == .vertical ? 3 : 24)
        .height(divider.orientation == .vertical ? 24 : 3)
        .opacity(divider.isRevealed ? 1 : divider.isAdjustable ? 0.4 : 0)
}
```

`SplitViewLayout()` is the layout of nothing - every panel at its declared
length - and writing it puts the sizes back. A panel is named in it by its
`id(_:)` where that is text, a whole number or a case spelled by one, else by
its place; a size stands only while its panel still declares the length it was
given against. It is `Codable` and kept as text under a persistent key:

```swift
extension PersistentKey where Value == SplitViewLayout {
    static let reviewSplit = PersistentKey("com.example.reviewSplit")
}

struct Review: View {
    @State(persistentKey: .reviewSplit) private var split = SplitViewLayout()

    var body: some View {
        VStack {
            SplitView(.horizontal, layout: $split) {
                Text("Source").id("source")
                Text("Preview").id("preview")
            }
            Button("Reset sizes") { split = SplitViewLayout() }
        }
    }
}
```

### Editing a panel's size

`layout[panel: key, along: axis]` reads or replaces one `SplitPanelAdjustment`.
The key is the immediate child's string or integer ID (`.text` or `.number`), its
raw value for an enum, or its zero-based `.position` for a child without such an
ID. Each adjustment pairs the declared length with the effective length. An
automatic panel can acquire a fixed length or a proportional share. A
proportional panel can acquire a new share, including zero. Fixed panels keep
their declared lengths.

Assign an adjustment under a new key when a new panel inherits its slot.
Assigning `nil` restores the declared length. The other axis keeps its own
adjustments. `slackAlong:` gives the proportional share of space remaining
after the last panel.

```swift
func transferWidth(in sizes: inout SplitViewLayout, from old: Int, to new: Int) {
    guard old != new else { return }
    let oldKey = SplitPanelKey.number(old)
    sizes[panel: .number(new), along: .horizontal] = sizes[panel: oldKey, along: .horizontal]
    sizes[panel: oldKey, along: .horizontal] = nil
}
```

## Declaring a workspace's layout

| Type or member | What it is |
| --- | --- |
| `SplitItem` | What a tab opens: `Hashable`, with the `Domain` of content a region may accept and the item's `splitDomain`. |
| `SplitDefaultDomain` | The `Domain` of an item that declares none; its one case, `.content`. |
| `SplitGroups` | A single region's tree: `.group(_:)` of items, `.columns`, `.rows`, `.size(_:minimum:maximum:)`, `.maximizationScope()`. |
| `SplitRegions` | Named regions, each `.region(_:title:accepting:content:)`, laid as `.columns` and `.rows`, with `.size` and `.maximizationScope()`. |
| `SplitArrangement` | A tree by the keys of declared openings - `.group(_:selected:)`, `.region`, `.columns`, `.rows`, `.size`, `.maximizationScope()` - for each of two arrangements. |
| `SplitInitialTab(_:_:)` | A declared opening: its key and its item. |
| `SplitLayout(_:)`, `SplitLayout(regions:)`, `SplitLayout(openings:landscape:portrait:)` | A layout of one region, of named regions, or of a landscape and a portrait arrangement. |
| `SplitVariant` | `.landscape` or `.portrait`: the arrangement the room shows. |

```swift
enum Note: String, SplitItem { case readme, todo, log }

let oneRegion = SplitLayout<Note>(.columns(
    .group([.readme, .todo]).size(.proportional(2), minimum: 200, maximum: 900),
    .rows(.group([.log]), .group([])).maximizationScope()
))
let domain: SplitDefaultDomain = Note.readme.splitDomain
print(domain == .content, oneRegion.regions.count)
```

```swift
enum Kind: Hashable { case document, tool }
enum Studio: SplitItem, Hashable {
    case file(String), console

    var splitDomain: Kind {
        switch self {
        case .file: .document
        case .console: .tool
        }
    }
}

let regions = SplitLayout<Studio>(regions: .columns(
    .region("editor", title: "Editor", accepting: .document, content: .group([.file("README.md")])),
    .region("tools", title: "Tools", accepting: .tool, content: .group([.console]))
        .size(.fixed(280), minimum: 160)
        .maximizationScope()
))

let arranged = SplitLayout<Studio>(
    openings: [SplitInitialTab("readme", .file("README.md")), SplitInitialTab("console", .console)],
    landscape: .columns(
        .region("editor", title: "Editor", accepting: .document, content: .group(["readme"], selected: "readme")),
        .region("tools", title: "Tools", accepting: .tool, content: .group(["console"])).size(.fixed(280))),
    portrait: .rows(
        .region("editor", title: "Editor", accepting: .document, content: .group(["readme"])),
        .region("tools", title: "Tools", accepting: .tool, content: .group(["console"])).maximizationScope()))
switch arranged.variant {
case .landscape: print("side by side", regions.regions.count)
case .portrait: print("one above the next")
}
```

## Reading a layout

| Member | What it reads |
| --- | --- |
| `regions`, `region(named:)` | The regions of the tree shown, in declaration order; one by its key. |
| `groups(in:)` | A region's groups in tree order. |
| `tabs(in:)`, `selected(in:)` | A group's tabs, each a `SplitTabContext` - `id`, `item`, and the `group` and `region` it stands in, nil while it stands in none - and the one it shows. |
| `openTabs` | Every opening, in the order it was opened. |
| `tree(in:)` | A region's `SplitTreeView`: `.group(id)` or `.branch(id, orientation, children)`. |
| `regionTree` | The regions and the branches between them: a `SplitRegionTreeView`, `.region(id)` or `.branch(id, orientation, children)`. |
| `activeGroup(for:)` | The group the user worked in last for a domain. |
| `isMaximized(_:)` | Whether a group or a tab is maximized. |
| `revision`, `variant` | A number each successful edit raises once; the arrangement shown. |

```swift
enum Kind: Hashable { case document, tool }
enum Studio: SplitItem, Hashable {
    case file(String), console

    var splitDomain: Kind {
        switch self {
        case .file: .document
        case .console: .tool
        }
    }
}

let layout = SplitLayout<Studio>(regions: .rows(
    .region("editor", title: "Editor", accepting: .document,
            content: .columns(.group([.file("README.md")]), .group([.file("TODO.md")]))),
    .region("tools", title: "Tools", accepting: .tool, content: .group([.console]))))
if case let .branch(between, orientation, children) = layout.regionTree {
    for case let .region(region) in children { print(between, orientation, region) }
}
for region in layout.regions {
    switch layout.tree(in: region) {
    case let .branch(id, orientation, children)?: print(id, orientation, children.count)
    case let .group(only)?: print(only, layout.isMaximized(only))
    case nil: break
    }
    for group in layout.groups(in: region) {
        let shown = layout.selected(in: group)
        for tab in layout.tabs(in: group) {
            print(tab.id == shown, tab.item, tab.group == group, tab.region == region, layout.isMaximized(tab.id))
        }
    }
}
print(layout.region(named: "tools") as Any, layout.openTabs.map(\.item))
print(layout.activeGroup(for: .document) as Any, layout.revision, layout.variant)
```

## Editing a layout

Each edit is one atomic change, raising `revision` once, or throws a
`SplitEditError` and changes nothing.

| Member | What it does |
| --- | --- |
| `open(_:at:)` | Opens an item at a `SplitTarget`, answering its new `SplitTabID`. |
| `close(_:)`, `move(_:to:)` | Closes, or moves, a `SplitSource`: `.tab(id)` or a whole `.node(id)`. |
| `split(_:toward:)` | Splits a group toward a `SplitEdge` - `.start`, `.end`, `.top`, `.bottom` - answering the new, empty, active group. |
| `select(_:)`, `activate(_:)` | Shows a tab in its group; makes a group, an empty one too, the one worked in. |
| `equalize(_:)`, `resetSize(_:)` | Gives a branch's children equal shares; takes back what the user sized. |
| `maximize(_:)`, `restore(_:)` | Maximizes a group or a tab within its scope, and restores it. |
| `unplace(_:)` | Takes a tab out of every group, keeping its opening. |

A group that a move empties leaves the tree, unless it is its region's only
group, and a branch left with one child gives that child its slot - so an edit
names what stands after the one before it. `SplitTarget` names where:
`.group(id, before: tab)`, the `.edge(of: node, _:)` of a group or branch, the
`.regionEdge(region, _:)` of a region, or a boundary
`.between(split:first:second:)` two neighbors still standing in that order.

```swift
enum Note: String, SplitItem { case readme, todo, log }

var layout = SplitLayout<Note>(.columns(.group([.readme]), .group([.todo])))
let region = layout.regions[0]
let left = layout.groups(in: region)[0], right = layout.groups(in: region)[1]
do {
    let log = try layout.open(.log, at: .group(left))
    let readme = layout.tabs(in: left)[0].id
    try layout.move(.tab(log), to: .group(left, before: readme))
    try layout.select(log)
    if case let .branch(columns, _, _)? = layout.tree(in: region) {
        try layout.move(.tab(log), to: .between(split: columns, first: left, second: right))
        try layout.equalize(columns)
        try layout.resetSize(columns)
    }
    let below = try layout.split(right, toward: .bottom)
    try layout.move(.tab(log), to: .group(below))
    try layout.activate(below)
    try layout.maximize(log)
    try layout.restore(log)
    try layout.maximize(below)
    try layout.restore(below)
    try layout.move(.node(below), to: .edge(of: left, .end))
    try layout.move(.tab(log), to: .edge(of: right, .end))
    try layout.move(.tab(log), to: .edge(of: left, .start))
    try layout.move(.tab(log), to: .regionEdge(region, .top))
    try layout.unplace(log)
    try layout.close(.node(left))
} catch let error as SplitEditError {
    switch error {
    case .missingSource, .missingTarget, .staleTarget: print("no longer stands", error)
    case .unsupportedTarget, .incompatibleDomain, .cycle: print("cannot go there", error)
    case .tooDeep, .exhausted: print("past the bounds", error)
    case .unknownResource, .invalidArchive: print("not a layout's", error)
    }
}
```

`SplitEditError` says why an edit was refused: `.missingSource`,
`.missingTarget`, `.staleTarget`, `.unsupportedTarget`, `.incompatibleDomain`
(a region refusing the item's domain), `.cycle` (a node moved into itself),
`.tooDeep` (nested past 64 levels), `.exhausted` (no number left to give),
`.unknownResource` (a bookmark naming what the application cannot resolve) and
`.invalidArchive` (a layout read back that does not fit).

## The workspace

| Member | What it does |
| --- | --- |
| `SplitWorkspace(_:tab:)` | Shows a `SplitLayout` state: each group as a panel, its tabs over the selected tab's content; each opening is the `SplitTab` the closure makes of its `SplitTabContext`. A divider the user moves writes the sizes into the layout once, when the user lets go. |
| `SplitTab(_:content:)` | A tab's title and its content, made the first time the tab is selected and kept while it stays open. |
| `.icon(_:)` | The picture beside the tab's title, wherever the workspace names the tab; the title stays its name to assistive technology. |
| `.panelToolbar(_:)` | The controls at the end of each panel's header, acting on its group, handed a `SplitGroupContext`: what a page's bar takes (`ToolbarBuilder`) - a button, a link, a menu, a toggle, words, room - each standing as written. A control's `.id` is its own within its group. |
| `.emptyPanel(_:)` | What the panel of an empty group shows below its header, handed its `SplitGroupContext`. |
| `.panelShape(_:)` | The outline of every panel - its header, tools and content - a `BoxShape`, square corners unless set, or a state of one. |
| `.headerSpacing(_:)` | The room between each panel's header and its content, nought unless set; or a state the host follows, describing no panel again. |
| `.dividerThickness(_:)`, `.dividerStyle(_:)`, `.divider(_:)` | The dividers, as a split view's. A workspace's take 8 unless set - the dots' 4, 6 on a phone or a tablet - and on macOS the room the system leaves around its floating sidebar. |
| `.onCloseRequested(_:)` | Answers each close the user asks, before anything closes: true closes, false keeps. |
| `.externalAddress(_:)` | The address that opens a tab's or a panel's items elsewhere, which each panel's `…` menu offers as Open separately; nil where a selection has none. |

A `SplitGroupContext` names its group (`id`), the `region` it stands in, the
`domain` that region accepts and the `selected` tab, nil while the group is
empty. A `SplitCloseRequest` names the `source` asked about - a tab, or a group
with every tab it holds - the `tabs` it would close and their `items`. The
answer may wait for the user; one that comes after the tab moved, the group's
tabs changed or the layout was read back closes nothing. With no policy, a
close the user asks for closes; a program's own `close` asks nothing. A
`SplitSelection` is what one source holds as the user points at it: the
`source`, its `tabs` in the order they stand, and `single`, its one item where
it holds one tab; `bookmark(mapping:)` writes it as a `SplitBookmark`, nil where
an item has no resource. Opening the address leaves the tab, its identity and
its unsaved words where they are. The application hears the address as any link
of its scheme and opens what it names.

```swift
enum Kind: Hashable { case document, tool }
enum Studio: SplitItem, Hashable {
    case file(String), console

    var splitDomain: Kind {
        switch self {
        case .file: .document
        case .console: .tool
        }
    }
    var title: String {
        switch self {
        case .file(let name): name
        case .console: "Console"
        }
    }
}

/// Text in what a link carries unchanged: letters, digits and `-._~`, every other byte as `%XX`.
func linkSafe(_ text: String) -> String {
    let kept = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~".utf8)
    let digits = Array("0123456789ABCDEF".utf8)
    var spelled: [UInt8] = []
    for byte in text.utf8 {
        spelled += kept.contains(byte) ? [byte] : [UInt8(ascii: "%"), digits[Int(byte >> 4)], digits[Int(byte & 15)]]
    }
    return String(decoding: spelled, as: UTF8.self)
}

/// One file by its name; a panel by its bookmark's JSON, spelled for a link; nothing for the console.
func address(of selection: SplitSelection<Studio>) -> String? {
    if case let .file(name)? = selection.single { return "example://studio/file/" + linkSafe(name) }
    guard case .node = selection.source, selection.tabs.count <= 50,
          let mark = selection.bookmark(mapping: { item -> String? in
              if case let .file(name) = item { name } else { nil }
          }),
          let json = try? mark.json else { return nil }
    return "example://studio/panel/" + linkSafe(json)
}

struct Desk: View {
    @State private var layout = SplitLayout<Studio>(regions: .columns(
        .region("editor", title: "Editor", accepting: .document, content: .group([.file("README.md")])),
        .region("tools", title: "Tools", accepting: .tool, content: .group([]))))
    @State private var shape = BoxShape.roundedRectangle(10)
    @State private var spacing = 4.0

    var body: some View {
        SplitWorkspace($layout) { tab in
            SplitTab(tab.item.title) { Text("Contents of \(tab.item.title)") }
                .icon(.edit)
        }
        .panelToolbar { group in
            Button("Close") {
                if let shown = group.selected { try? layout.close(.tab(shown.id)) }
            }
        }
        .emptyPanel { group in
            VStack {
                Text(group.region == layout.region(named: "tools") ? "No tool open" : "No file open")
                Button(group.domain == .document ? "New file" : "Open the console") {
                    _ = try? layout.open(group.domain == .document ? .file("Untitled") : .console, at: .group(group.id))
                }
            }
        }
        .panelShape($shape)
        .headerSpacing($spacing)
        .dividerStyle(.capsule)
        .divider { divider in
            Capsule().fill(divider.isHovered ? Color.orange : .gray).width(4).height(24)
        }
        .onCloseRequested { request in
            if case .node = request.source { return request.tabs.count == 1 }
            return !request.items.contains(.console)
        }
        .externalAddress { selection in address(of: selection) }
    }
}
```

A panel is a `.rectangle` unless `panelShape` gives another `BoxShape` -
`.roundedRectangle(radius)`, `.capsule` or `.ellipse`; a state of one describes
the panels again as it changes.

## Bookmarks

A `SplitBookmark` is what a tab, a group or groups hold, written to open them
in another window: each group's resources in order and the one it shows, and
the axes, sizes and shares between groups. It names resources by the
application's keys and holds no tab or group number; the window opening it
gives fresh ones.

| Member | What it does |
| --- | --- |
| `SplitBookmark(single:)` | One group holding one tab: the bookmark of a single resource. |
| `json`, `SplitBookmark(json:)` | The bookmark as text - equal bookmarks one text, a resource's own encoding's error thrown - and read back from any spelling, nil for text that is no bookmark. |
| `resources`, `selectedResources` | Every resource, and the one each group shows, group after group in the order they stand. |
| `singleResource` | The one resource of a bookmark of one group holding one tab; nil for any other. |
| `open(_:in:resolving:)` | Opens it in a region of a layout, each resource a new tab of the item `resolving` gives: in place of the region's one empty group, else beside its groups, toward their end. It answers the new tabs; a resource given no item throws `.unknownResource`, one of another domain `.incompatibleDomain`, and the layout stays as it was. |

```swift
enum Note: String, SplitItem, Codable { case readme, todo }

var layout = SplitLayout<Note>(.group([]))
let mark = SplitBookmark(single: "todo")
do {
    guard let read = SplitBookmark<String>(json: try mark.json) else { return }
    print(read.resources, read.selectedResources, read.singleResource as Any)
    let opened = try layout.open(read, in: layout.regions[0]) { Note(rawValue: $0) }
    print(opened)
} catch {
    print(error)
}
```

## Identities

`SplitTabID`, `SplitNodeID` and `SplitRegionID` name an opening, a group or
branch, and a region within one layout. Each is the `rawValue` number the layout
gave, `Codable` and kept with it; a live layout never gives a closed tab's
number again.

```swift
enum Note: String, SplitItem { case readme }

let layout = SplitLayout<Note>(.group([.readme]))
let region: SplitRegionID = layout.regions[0]
let group: SplitNodeID = layout.groups(in: region)[0]
let tab: SplitTabID = layout.tabs(in: group)[0].id
print(region.rawValue, group.rawValue, tab.rawValue)
```

## Keeping a layout

`SplitLayout` is `Codable` where its item is, and kept under
`@State(sceneKey:)` or `@State(persistentKey:)`; read back, it lands over the
layout the state declares ([Keep a layout](workspace-layout.md#keep-a-layout)).
`SplitViewLayout` is kept the same way (above).

```swift
enum Note: String, SplitItem, Codable { case readme, todo }

extension PersistentKey where Value == SplitLayout<Note> {
    static let desk = PersistentKey("com.example.desk")
}

struct KeptDesk: View {
    @State(persistentKey: .desk) private var layout = SplitLayout<Note>(.columns(.group([.readme]), .group([.todo])))

    var body: some View {
        SplitWorkspace($layout) { tab in SplitTab(tab.item.rawValue) { Text("…") } }
    }
}
```

## Styles

A style writes a workspace's and a split view's own members as their
modifiers do:

```swift
enum Note: String, SplitItem { case readme }

let spaced = StyleSheet {
    Style<SplitView>().dividerThickness(4).dividerStyle(.dots)
    Style<SplitWorkspace<Note, Text>>().headerSpacing(6).dividerThickness(12)
}
```

A workspace's own parts wear the library's look under keys of their own; a
style filed under a key stands over it member by member, and the style every
button, text or stack of the application wears does not reach them
([Workspace layout values](workspace-layout.md#tabs-tools-and-empty-panels)).

| Key | What wears it, and its look |
| --- | --- |
| `Surface` `.panel` | Every panel's ground and outline: a quiet gray with a hairline, in the workspace's `panelShape`. |
| `Surface` `.panelHeader` | The ground under a panel's header while its content runs under it (`.ignoresSafeArea(.top)`): the panel's own ground, nothing of its outline. |
| `Stack` `.panelTab` | The box of a tab its panel does not show: padding, a clear ground and shape. |
| `Stack` `.panelSelectedTab` | The box of the tab its panel shows: a faint rounded ground. |
| `Text` `.panelTabTitle`, `.panelSelectedTabTitle` | A tab's words, dimmed; the shown tab's, semibold. |
| `Image` `.panelTabIcon` | The picture beside a tab's words, 16 points square. |
| `Button` `.panelMenu` | A panel's `…` menu: plain, no frame, a ground under the pointer only. |
| `Button` `.panelPicker` | The button choosing the panel a narrow workspace shows: plain. |
| `Button` `.panelTool` | A button `panelToolbar` puts in a header that asks for no style of its own: plain. |
| `Toggle` `.panelTool` | A toggle's button `panelToolbar` puts in a header that asks for no style of its own: as plain as the buttons, the same on and off - its state shown by the picture of each, or by a fill its style gives `.controlState(.on)`. |
| `Button` `.panelTabPicker` | The button standing for the tabs that do not fit a header: plain, in the shown tab's font, its picture as large as the tabs'. |

```swift
let workspaceLook = StyleSheet {
    Style<Surface>(.panel).background(.white).stroke(.lightGray)
    Style<Surface>(.panelHeader).background(.blur(.thin))
    Style<Stack>(.panelTab).padding(horizontal: 8, vertical: 4)
    Style<Stack>(.panelSelectedTab).background(.accent).shape(.capsule)
    Style<Text>(.panelTabTitle).textColor(.gray)
    Style<Text>(.panelSelectedTabTitle).textColor(.white).font(.size(13))
    Style<Image>(.panelTabIcon).width(14).height(14)
    Style<Button>(.panelMenu).textColor(.white)
    Style<Button>(.panelPicker).textColor(.white)
    Style<Button>(.panelTool).textColor(.white)
    Style<Toggle>(.panelTool).textColor(.white).controlState(.on) { $0.background(.white.opacity(0.2)) }
    Style<Button>(.panelTabPicker).textColor(.white)
}
```

## Contracts

Each element's contract declares what it is and the members a view, a style, a
test and a host write and hear through; the control pages list each member and
what every host does with it.

| Contract | Members an application reaches |
| --- | --- |
| [`SplitViewContract`](../controls/SplitView.md) | `orientation`; the tiers `LayoutContract` and `DividedElementContract`. |
| [`SplitWorkspaceContract`](../controls/SplitWorkspace.md) | `headerSpacing`, which `SplitWorkspaceProperties` writes; the same tiers. |
| [`SplitDividerContract`](../controls/SplitDivider.md) | `contextChanged`, the host's report of a divider's state, which reaches the application as the `SplitDividerContext` of its `.divider` drawing; the tier `FocusElementContract`. |
| `DividedElementContract` | `dividerThickness` and `dividerStyle`: what `DividedElement` - a split view, a workspace - and a style for one set. |

A modifier writes its member; `setValue` writes the same member by its contract:

```swift
enum Note: String, SplitItem { case readme }
@State var layout = SplitLayout<Note>(.group([.readme]))

let turned = SplitView(.horizontal) {
    Text("Source")
    Text("Preview")
}
.setValue(SplitViewContract.orientation, .vertical)
.setValue(DividedElementContract.dividerThickness, 4)
.setValue(DividedElementContract.dividerStyle, .dots)
let spaced = SplitWorkspace($layout) { tab in SplitTab(tab.item.rawValue) { Text("…") } }
    .setValue(SplitWorkspaceContract.headerSpacing, 6)
```
