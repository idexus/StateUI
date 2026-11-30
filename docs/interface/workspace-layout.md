# Workspace layout values

`SplitLayout<Item>` records the regions, groups and open tabs in a workspace.
It is a Swift value. A copy can be edited independently. The application's
`SplitItem` identifies a resource, such as a file, and supplies its domain.
An opening has its own `SplitTabID`, so opening the same file twice creates
two tabs. Moving a tab preserves its ID and its application value.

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
throws `SplitEditError.incompatibleDomain` and preserves the entire layout.

## Address and edit

| Address | What it identifies |
| --- | --- |
| `SplitRegionID` | A fixed region in the workspace. `regions` returns regions in declaration order. |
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
restores their declarations.

`select(_:)` activates the selected tab's group. `activate(_:)` also accepts
empty groups. `activeGroup(for:)` remembers the last active group in each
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
