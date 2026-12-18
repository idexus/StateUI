# Composition and identity

StateUI applications build larger meanings from small native primitives.
Composition stays in Swift; identity lets the differ preserve the native
controls, state, focus, caret, and scroll positions that belong to that
meaning.

## Composed views

A `View` declares one semantic component and returns the views it is
made from:

```swift
struct StatusBadge: View {
    let title: String
    let ready: Bool

    var body: some View {
        HStack {
            Rectangle()
                .fill(ready ? .green : .gray)
                .width(8)
                .height(8)
            Text(title)
        }
        .spacing(8)
    }
}

StatusBadge(title: "Archive", ready: true)
    .margin(12)
```

The initializer carries the component's purpose. Optional presentation and
behavior are modifiers. A composed view receives the modifiers common to
every view; a control-specific modifier belongs inside the component, on the
control that actually implements it.

A composed view does not create an extra native wrapper. Its placeholder gives
the differ an ownership boundary, then resolves to `body` when that boundary
must be described. This keeps composition cheap while giving local state and
invalidation a precise owner.

Prefer composition when several primitives together express an application
concept. Add a base control only when the behavior has one honest native
contract across the target platforms or belongs to an optional provider.

A modifier specific to the composed concept returns another `Self`:

```swift
struct Badge: View {
    private var color = Color.cornflowerBlue

    var body: some View {
        Text("New")
            .textColor(.white)
            .background(color)
    }

    func color(_ value: Color) -> Self {
        var copy = self
        copy.color = value
        return copy
    }
}

Badge()
    .color(.gold)
    .margin(8)
```

Write a component-specific modifier before common view modifiers. A common
modifier such as `margin` returns StateUI's modified wrapper, whose surface is
the shared view contract rather than the original component's custom methods.
The library's own composed views - `ItemsView`, `CarouselView`,
`Layout`, `PositionDots` - take their own modifiers and the common ones
in any order, as a control does.

## What makes a composed view rebuild

When a parent is described again, the differ compares what each composed child
was built with. Equal comparable inputs allow the complete child subtree to be
carried without rebuilding it. The comparison follows the semantic kind of an
input:

| Input | What is compared |
| --- | --- |
| value conforming to `Equatable` | value equality |
| ordinary class | object identity |
| `@Binding` | the state's storage being borrowed and the part of it lent - the whole, a field, a position - not its current value |
| owned `@State` | the adopted storage box |
| `@Environment` | the resolved object |
| opaque closure or value | not comparable, so the view rebuilds |

This comparison complements read tracking. A changed input rebuilds the child;
a write to state the child read also rebuilds it. A binding passed through but
not read remains a stable channel and does not become a reason to rebuild.

The comparison always errs toward rebuilding. An input whose equality cannot
be established is never assumed unchanged.

## Element identity

Identity answers one question: which element in the new description continues
which element from the previous description? A continuing element keeps its
native control, local state, handlers, focus, caret, selection, and other
platform-owned standing state.

StateUI resolves identity in this order:

1. An explicit `.id(...)` written by the application.
2. The item identity supplied by `ForEach`.
3. The stable path recorded by `ViewBuilder`, including conditional branches.
4. Position among siblings when no stronger identity exists.

An explicit ID must be unique among siblings and stable while the element
means the same thing. Equality uses the ID's value, so two different IDs can
have the same printed description. Identify a class instance by a stable
property it owns. A duplicate ID among siblings produces a diagnostic.

By default, the same ID under two parents identifies two elements. To move
one view between parents, reserve its ID on a common ancestor with
[`.identityScope(keeping:)`](layout.md#identity-across-layouts).

```swift
struct FileRow: View {
    let path: String
    @State private var name = ""

    var body: some View {
        TextField($name)
            .placeholder(path)
            .id(path)
    }
}
```

`.id` is internal tree identity. `.accessibilityIdentifier` is a stable external handle
for platform automation. `.control` pins the handle an action reaches the element through. These
three names solve different problems and do not replace one another.

## Builders and conditional identity

`ViewBuilder` records the statement and branch that produced each child, and
several statements are `Statements`, each keyed by its number. A
view after an optional branch therefore keeps its identity when that branch
appears or disappears:

```swift
@State var signedIn = false
@State var search = ""

VStack {
    if signedIn {
        Text("Welcome")
    }

    TextField($search)
}
```

The `TextField` remains the second statement in the builder even while its
flattened array position changes. Its native focus and caret do not belong to
the temporary array index.

An `if` and its `else` have distinct builder paths. Without an explicit
identity, switching branches replaces the element even when both branches
create the same control type.

A view whose type a value chooses - one of several kept together, or one held
as `any View` - goes in as an `AnyView`:

```swift
let samples: [String: AnyView] = [
    "Text": AnyView(Text("Hello")),
    "Button": AnyView(Button("Press") {}),
]

VStack {
    samples["Button"] ?? AnyView(Text("None"))
}
```

Its type no longer tells what it holds, so where a type can say it, it keeps
saying it: an `if`/`else` of views is one view, and a `ViewScope` holds one.

A plain `for` is deliberately unavailable inside `ViewBuilder`. Use `ForEach`
so each repeated child has an item identity:

```swift
let names = ["Ada", "Grace", "Linus"]

VStack {
    ForEach(names) { name in
        Text(name)
    }
}
```

Items must be distinct. If complete values repeat or are not `Hashable`, pass a
stable distinct key path with `ForEach(items, id: \.id)`.

## State follows identity

State declared by a value-type composed view survives because the differ adopts
the previous element's state storage before building its new value. The rule is
simple: same identity and same composed-view type means the same owned state.
A different identity or view type starts from the declaration's initial value.

Moving an identified row preserves its state. Removing the row normally
ends that state, so reintroducing its ID later creates a new element.
An [identity scope](layout.md#identity-across-layouts) lets you keep a
previously shown view alive while none of its branches are visible.

## Element lifetime

`onCreated` and `onDestroying` describe membership in the StateUI tree, not
allocation of a platform object:

```swift
@State var visible = true
@State var log: [String] = []

VStack {
    Button(visible ? "Hide" : "Show") { visible.toggle() }

    if visible {
        Text("Draft")
            .onCreated { log.append("created") }
            .onDestroying { log.append("destroying") }
    }
}
```

`onCreated` runs once after the render that first describes the element has
walked the tree. State and environment already resolve, and writes made before
the handler's first suspension can enter that render's patch.

`onDestroying` runs once after the first render that no longer describes the
element. Its state and environment still answer, which makes it the place to
save local work or stop a resource owned by that element. Descendants destroy
inside-out before a replacement is created; creation runs outside-in.

Rebuilding or carrying an existing element is neither creation nor destruction.

Both come once, so neither names a policy, even when it awaits. An
`onCreated` still awaiting when its element leaves is cancelled and changes
nothing from then on; an `onDestroying` runs to its end.

## Reacting to a changed value

`onChanged` compares one `Equatable` value with the value the same element
carried in its previous description:

```swift
@State var step = 0
@State var direction = ""

Text(direction)
    .onChanged(step) { old, new in
        direction = new > old ? "forward" : "back"
    }
```

It does not run on the first description; use `onCreated` when arrival itself
requires work. Multiple watchers are paired by modifier order. If their count
changes, the element starts watching afresh; a watcher whose value type
changed starts over alone, instead of matching an unrelated slot.

A watcher belongs to the view it is written on. One written in a branch of an
`if` is that branch's view's and starts afresh as the other branch shows; one
written on a composed view watches while that view stands, whichever branch
its body shows. A `ViewScope` is such a view written in place - no view and
no layout of its own, holding one view - so a value watched across a
condition is watched on the scope holding it:

```swift
struct AccountPage: View {
    @State var signedIn = false
    @State var changes = 0

    var body: some View {
        ViewScope {
            if signedIn {
                Text("Signed in")
            } else {
                Button("Sign in") { signedIn = true }
            }
        }
        .onChanged(signedIn) { changes += 1 }
    }
}
```

A handler that awaits names what a newer change does while it runs - a search
cancels the one before it:

```swift
@State var query = ""
@State var results: [String] = []

Text(results.joined(separator: ", "))
    .onChanged(query, policy: .cancelPrevious) { _, new in
        try await Task.sleep(for: .milliseconds(250))
        results = ["\(new) 1", "\(new) 2"]
    }
```

Handlers run after the tree walk. A write made by a handler can therefore be
settled safely. A handler that unconditionally changes the value it watches
creates a feedback loop; every such write needs a stopping condition.

## What outlives a branch

A composed view, a `ViewScope` or an `if/else` builds one view or another as
its state moves, and the view it showed is replaced. What is written on it to
last as long as it stands - `.onChanged`, `.onCreated` and `.onDestroying`,
`.onHostEvent`, `.sheet` and `.popover` - stays through the switch: a watch
keeps watching, a sheet stays shown, and `.onDestroying` runs once the view
itself leaves.

```swift
struct AccountPage: View {
    @State var signedIn = false
    @State var showsHelp = false

    var body: some View {
        ViewScope {
            if signedIn {
                Text("Signed in")
            } else {
                Button("Sign in") { signedIn = true }
            }
        }
        .sheet(isPresented: $showsHelp) { Text("Help") }
    }
}
```

Signing in while the help shows leaves it shown. What is about the look - a
margin, an opacity, a handler of the view's own events - stands on the view
shown, branch by branch. Such a view stands on an anchor: an element with no
view and no layout of its own, which a layout places as what it holds. It is
made only where the view may build one root or another, as its type tells - a
view whose body is a `VStack` keeps one root and needs none. An `.id` written
on the view stays the view's, before `.onCreated` or after it: a test finds
the list by it, not the element around it.

## Build diagnostics

Call `debugInfo()` inside the description whose work you want to understand:

```swift
struct BuildProbe: View {
    @State private var count = 0

    var body: some View {
        VStack {
            Text(debugInfo())
            Button("Build") { count += 1 }
            Text("\(count)")
        }
    }
}
```

It reports the current composed view, its build count, and why it is being
described: first time, a named state it read, the whole tree, or with its
parent. It is a reading taken during construction and has no meaning outside a
build scope.

The Inspector records complete render passes only while it is open or host
logging is enabled. Offer it from a page toolbar and optionally give the scene
its own inspector window:

```swift
struct EditorPage: View {
    @Environment(\.window) private var window
    @State private var text = ""

    var body: some View {
        TextEditor($text)
            .toolbar { Button("ⓘ") { window.toggleDebugInspector() } }
    }
}

struct EditorScene: Scene {
    var body: some Scene {
        WindowGroup { EditorPage() }
        Window(.debugInspector) { DebugInspector() }
    }
}
```

The inspector shows what caused each pass, whether a composed view was built,
carried, or walked, the Swift and host costs, and how many native controls were
made or kept; its Complaints list what the library said, newest first. It records nothing while closed, so applications that do not use
it pay only disabled checks.

Set `STATEUI_INSPECT=1` in the host process to emit the same render record as
diagnostic text from the first pass. Use this for automated runs or a problem
that happens before the inspector can be opened. `STATEUI_TALLY=1` writes the
running totals instead: messages applied, controls made and kept, renders, the
elements alive, the runs under way or waiting and the host's native views alive -
the numbers that tell a page left in memory from one let go. A line prints as
a render is applied, and a platform may let a page's views go as its
transition ends, after that: read what a page let go on a render that follows
its leaving. Both go to the
standard error, which an Android application sends to logcat; `stateui run`
hands every `STATEUI_` variable of its environment to the application:

```bash
STATEUI_TALLY=1 stateui run --project apps/Gallery --host android --device emulator-5554
```

### Complaints

When an application hands the library something it cannot use - a carousel's
fade of 1.4, a write from a run that a later event, or its element leaving,
superseded - the library carries on
with what it can use and says so once per process - in the host's log, where
the host keeps one, else on the standard output. What no value can mend stops
the application instead: one persistent key's name given two types
([Persistent state](../concepts/state-and-reactivity.md#persistent-state)).
An application routes those complaints to its own log or crash reporter, each
on the thread that complained:

```swift
struct LoggingApp: Application {
    init() {
        Complaints.route { complaint in
            print("[StateUI] \(complaint)")
        }
    }

    var body: some Scene { WindowGroup { Text("Hello") } }
}
```

`Complaints.route(to: nil)` sends them back to the host's log, or to the
standard output where the host keeps none.

A complaint is a `Complaint`: its `message`, the words for a reader, and its
`code`, which names the complaint. The words may be mended between versions;
the code stays, so a test and a log's reader ask for the code -
`complaint.code == .repeatedIdentity`. Written out, a complaint is its code
in brackets before its words, `[REPEATED_IDENTITY] two siblings share …`. A
complaint the library has given no code yet has a `code` of nil and is
written as its words alone; a code is compared, never switched over, as the
library comes to name more:

| Code | Said when | What to do |
|---|---|---|
| `HANDLER_FAILED` | A handler threw an uncaught error in a test window | Inspect the window's complaints and use `checkForUnhandledErrors()` for [outstanding errors](testing.md) |
| `UNSUPPORTED_CONTEXT` | A container cannot show a separate context menu on `Menu` or a search field in a standalone toolbar or bottom bar | Put commands inside `Menu`. Use the page toolbar for search or put the field beside the toolbar. |
| `REPEATED_IDENTITY` | Two siblings were given one identity | Give each its own, `id:` |
| `SUPERSEDED_RUN` | A change came from a run that a later event, its task's cancellation or its element leaving superseded | Give work that must outlive its element a task of its own |
| `ELEMENT_GONE` | A part of a state named an element its collection no longer has | Hand on the element's identity, not its index |
| `EMPTY_VIEWPORT` | A list with items stands with no room to show one once its page settles | Give the list the height it lacks - in a row, the width - or stand it in a Grid that fills its room ([Collections](controls-and-input.md#collections)) |

## Recovery and resynchronization

Normal renders are sparse: unchanged properties, handlers, driven bindings,
and children are absent from the patch. If a host reports that it lost its
tree, the renderer sends one complete generation. That pass builds even the
composed views that an ordinary render could carry, because the host needs
every effective field once. It still reconciles against the retained tree, so
the same identities and current state reconcile the complete native hierarchy
without creating or destroying continuing elements. Application code does not
maintain a second recovery path. The exact update semantics are defined in
[Host contract](../internals/host-contract.md).
