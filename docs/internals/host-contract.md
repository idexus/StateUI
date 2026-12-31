# Host contract

Every host is Swift in the application's process and consumes a typed sparse
render through `HostBoundary`, behind `@_spi(Host)`. Code in a platform's own
language - Java through JNI, C++ behind a C ABI - is a relay beneath the host.

## One process, one host

One process owns one `Renderer.shared` and one host adapter. Every scene and
window belongs to the renderer's single application tree and shares its render
generation, state board, handler registry, act queue, and display cycle.
Multi-window support creates more native windows inside
that tree; it never starts another renderer or host.

Start the chosen platform host once, after registering the application. A
second host in the same process would consume the same singleton state without
an independent generation or identity namespace and is therefore unsupported.

## Sparse patches

```swift quote
struct HostRender {
    let generation: Int32
    let complete: Bool
    let root: HostPatch
    let returnsAs: [ElementID: ElementID]
    let changes: [HostPresentationChange]
    let shownReadings: [HostShownReading]?
}

struct HostPatch {
    let id: ElementID
    let type: NodeType

    var menuKey: HostMenuKey?
    var frames: HostFrameUpdate?
    var scopedIdentity = false
    var wrapsContent: Bool?

    var replace = false
    var properties: [PropertyKey: MemberValue] = [:]
    var clearedProperties: [PropertyKey] = []
    var describedMotions: [PropertyKey: HostDescribedMotion] = [:]
    var driven: HostDrivenUpdate?
    var consumed: HostConsumedUpdate?
    var layout: HostLayoutUpdate?
    var interaction: HostInteractionUpdate?
    var events: HostEventUpdate?
    var layoutMotion: HostLayoutMotion?
    var children: HostChildrenUpdate = .unchanged
}

enum HostChildrenUpdate {
    case unchanged
    case changed([HostPatch])
    case arranged([HostPatch])
}

enum HostDrivenUpdate {
    case replace([PropertyKey: HostStateAttachment], covered: [PropertyKey] = [])
    case cover([PropertyKey])
}

enum HostConsumedUpdate {
    case replace([HostStateAttachment])
}

enum HostLayoutUpdate {
    case replace(HostLayoutProgram)
    case clear
}

enum HostInteractionUpdate {
    case replace(HostInteraction)
    case clear
}

enum HostFrameUpdate {
    case replace(HostFrameRequest?)
}

enum HostEventUpdate {
    case replace([EventKey: Int32])
}

struct HostStateAttachment {
    let state: Int32
    let direction: AttachmentDirection
    let door: AttachmentDoor
    let laneKind: LaneKind?
    let lane: Int?
}

struct HostDescribedMotion {
    let law: MotionLaw
}

struct HostLayoutMotion {
    let law: MotionLaw
    let lanes: MotionLanes
}
```

Absence is meaningful:

- `nil` and `.unchanged` mean no update;
- `.replace([:])` clears a complete binding or event map, and `.replace([])`
  lets every followed state go;
- `.clear` ends the element's layout program, or what the user's hand moves on
  it;
- `HostFrameUpdate.replace(nil)` lets the element's frame key and its collector
  go;
- `wrapsContent` says the first child as written stands for the element, and
  the others are its own: an inset's layer, for one;
- `.arranged([])` removes every child;
- `HostDrivenUpdate.cover` keeps every attachment and says which properties a
  state the control is in covers now, and none of the others: while covered,
  the host shows the value in `properties` in place of the state's, and the
  state's channel goes on;
- `replace` rebuilds the native element from a complete patch for that
  identity.

Explicit `.id()` wins, then a `ForEach` item identity, then builder path, then
position. Swift owns matching and diffing; a host does not infer identity from
native objects.

Literal string ids keep their names; other authored values receive opaque
numbers. A node's diagnostic description is not a lookup key. Menus also
carry `menuKey`, which compares authored values across page levels separately
from scoped element identity. It is present on complete named menu/entry
descriptions and retained through sparse updates; standard menu roles are
typed values, never inferred from strings.

## Apply order

A host applies one generation as one transaction:

1. take a patch computed against the last generation applied in full; a
   drift found while it applies - a sparse message about a tree the host does
   not hold - refuses the whole message, and the whole tree is asked for once
   ([patch intake](../design/host/patches.md#patch-intake));
2. find the mounted element by `ElementID`, or create the native object for
   a new complete patch;
3. replace an element only when `replace` says so;
4. clear `clearedProperties`, then take the changed `properties`;
5. replace driven bindings, followed states, the layout program, the
   interaction - `.clear` takes it away - and event subscriptions only when
   their optional update is present - a followed
   state is a consumer of its channel as a driven one is
   ([state channels](../design/host/motion.md#state-channels)), and a layout
   program is told the room the element stands in and asked after each
   cycle that stirred it and at each frame its parameters moved
   ([a layout program](../design/host/layout.md#a-layout-program));
6. apply the changed layout motion;
7. reconcile children according to `changed` or `arranged`;
8. tell the native half the element's changes with its children in place:
   each property - its animation beginning there, along its `describedMotions` -
   the stacking, the enablement and the direction;
9. detach every external subscription, recognizer, menu, timer, and native
   object belonging to an element that left;
10. retain the generation only after the transaction is complete.

`HostChildrenUpdate.changed` is a sparse path to descendants. It never changes
the sibling arrangement. `arranged` is the complete ordered list and is the
only case from which a host may infer insertion, removal, or movement.

## Handler identity and lifetime

`HostEventUpdate.replace` is the complete event-to-handler map for one element.
When the set of handled events is unchanged, the handler ids stay stable and no
event-map patch is needed. A rebuilt description replaces the Swift closure
registered under that id, so a native subscription invokes the current
captures without being detached and added again. A carried composed view
takes afresh the handlers its parent wrote on it, under the ids it keeps; the
handlers inside it keep the closures they registered, as their description
was not rebuilt.

A complete resynchronization sends the complete event map with those same
stable ids. When an event is removed, an explicit map replacement makes the
host detach its native callback and StateUI retires the handler. When an
element leaves, all handler ids owned by it stop answering. A late native
callback for a removed element is ignored; it must never reach a closure now
owned by another identity.

## Generations and recovery

The host calls `HostBoundary.render(baseline:)` with the last generation it
applied successfully. The renderer returns a sparse patch only when that
baseline is its current generation. On the first render, for baseline zero, or
for any mismatched baseline, `complete` is true and the root patch describes
the complete current tree.

Zero is reserved for “start over” and is never issued as a generation. The
renderer increments with wrapping arithmetic and skips zero. A host that loses
its mounted tree, rejects a transaction, or cannot prove its baseline requests
a complete render instead of applying a later sparse patch to uncertain state.

A complete render changes how much the message carries, not Swift identity.
The renderer still reconciles against its retained tree, so element ids,
`@State` storage, handlers, and unchanged composed descriptions keep their
identity. The host reconciles the complete hierarchy from that result; it does
not ask the application to construct a separate recovery tree.

## State cycles

The host resolves every `HostStateAttachment` against the state board owned by
StateUI. `AttachmentDirection` states which direction may write. `AttachmentDoor`
states whether the channel carries a discrete value, channel lanes, text, a
feed, or another declared host shape.

On a native display frame the host:

1. commits the user's reports since the last frame as one batch;
2. advances active property animations, layout motion, and state channels;
3. runs the core's cycle: pending program writes latched, StateUI engines run
   in deterministic priority order, and the complete value and changed-lane
   mask published for every changed state;
4. presents what moved to the elements it touched - found by their mount and
   by the states they present - deepest first, then renders when the core
   needs one;
5. requests another display frame only while motion or an engine continues.

A change may say the state is `renewed`: its value is another model's now.
The common host layer ends that state's animation with no answer - the core
answered its waiter - and takes every lane a hand holds of it
(`StateChannels.receive`); an adapter does nothing of its own.

All channel values emitted by one clock tick are applied in one post-order tree
walk, so a shared ancestor is rearranged once for that frame. A native host
updates ordinary content views in place; it reconciles scene and window chrome
only when the changed property is presented by that outer shell.

Native input is committed to the matching channel before its event handler is
dispatched. Program writes never dispatch user events. Motion completion lands
on the exact destination once, and an interrupted awaited movement answers that
it did not reach its target.

Each lifecycle phase a host reports - a scene's, a window's or a page's - is
rendered before its next report, so the application sees every phase: a push
that raises a page's `appearing` and `navigatedTo` in one native move reports
them one render apart. A host may batch a user's change with the reports it
causes, never two phases into one render.

## Vocabulary ownership

Every element's contract declares the layer that realizes it, and so does each
of its members - an `ElementLayer`:

- `native`: every base host is required to map the semantic capability to its
  toolkit;
- `adaptive`: each host follows its platform convention while preserving the
  StateUI state contract;
- `stateUI`: StateUI decides it, in the core or the shared host layer, and the
  host draws what was decided;
- `structure`: it carries tree or protocol structure;
- `provider`: an optional package owns the capability.

`NodeType`, `PropertyKey`, `EventKey`, and `ActKey` remain open at the value
level. An extension or provider that introduces one must also supply the host
adapter, tests, Gallery coverage, and documentation that give it meaning. A
host shows an unknown node as unsupported, and an unknown property has no
effect. A token alone is not an implementation.

What each host realizes is in the [control
dictionary](../controls/README.md) and the [platform
contract](../platform-contract.md), by the verdict of a test.

A public control belongs in the base library only where the host families
support one honest meaning, or where StateUI derives it once from smaller
pieces they do support. An optional capability belongs to a provider package,
and what meets neither does not stay as an inert name. How such a change goes
through every layer: [Changing the public
contract](development.md#changing-the-public-contract).

## Thin native hosts

A host is an adapter. It owns:

- creation and lifetime of native objects;
- property and child-patch application;
- native input and lifecycle reports;
- layout integration with the toolkit;
- display-frame property and layout motion.

The host does not own a second description tree, diffing model, router, or
state system. Anything an element attaches outside its native subtree is
detached when that element leaves. No host object may strongly retain a control
after its element is dropped. What every host shares - the mounted tree, the
turn and the frame, the animations, the layout arithmetic and the rules of the
user's input - is the [host layer](host-layer.md), which every host runs on.

Platform-native classes are implementation choices behind semantic StateUI
tokens. They never enter application source, `HostPatch`, event payloads, or
state values.

Each host is a sibling package linked to the `StateUI` library, so platform
dependencies never enter the core. `Layout` and
`CarouselView` are StateUI's own layouts: a host stands the custom layout on its
ZStack and wears the run of placements it is handed, and neither justifies a
larger renderer surface.

## Collections

`ItemsView` is the shared collection surface. StateUI owns the item order, the
identities, their changes, and the subtree for an identity; the toolkit owns
the viewport, cell reuse, input, keyboard navigation, and accessibility. The
adapters are `NSCollectionView`, `UICollectionView`, Android `RecyclerView`,
WinUI `ItemsView`, and GTK 4 `GtkListView` or `GtkGridView`.

Nothing new crosses the boundary for it. Every identity the list shows, in
order and in sections, is one property, `ItemsViewContract.items`. The
identities within reach of those the host holds in its cells - as many
before and after each cell as the cells hold, eight at least - come back as
an event, `itemsReachChanged`, and the element's children are those entries
alone, each keyed by its identity; the host layer's `ItemHolders` sends the
event, asks for the next ones half a reach before a cell finds one unbuilt,
and runs the turn at once, so the toolkit's synchronous call for a cell
finds its subtree mounted ([items](../design/host/items.md)).

## Values a host is handed

Every carried value is one case of `MemberValue`:

| Value | Meaning |
| --- | --- |
| `.bool` | true or false |
| `.number` | a `Double` |
| `.string` | authored text |
| `.numbers`, `.strings` | homogeneous lists |
| `.bytes` | a run of bytes - a file's contents |
| `.color` | four RGBA channels |
| `.values` | a list of values of different kinds |
| `.enumeration` | an `Int32` member of a closed StateUI vocabulary |
| `.name` | an open, author-named vocabulary |
| `.nothing` | semantic absence |

`.string`, `.enumeration`, `.name`, and `.nothing` are not interchangeable.
Authored text remains text; closed library vocabulary has stable StateUI
numbers; open names stay names; absence never borrows an empty string,
sentinel number, or empty list.

The patch is deterministic. Every dictionary- or set-derived collection is
sorted by its stable StateUI name, so the same session renders the same
patches in every run.
