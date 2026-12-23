# Interaction and actions

StateUI distinguishes three things:

- state says what the interface currently means;
- an event reports something the user or platform committed;
- an action asks the host to do something that cannot be represented as a
  standing value.

Keeping those roles separate prevents application writes from masquerading as
input and keeps native methods out of the description tree.

## Event handlers

Typed handlers are modifiers on the element that reports them:

```swift
@State var count = 0
@State var value = 0.0
@State var lastChange = ""

VStack {
    Button("Count") { count += 1 }

    Slider($value)
        .onValueChanged { newValue in
            lastChange = "User chose \(newValue)"
        }

    Text(lastChange)
}
```

Handlers run in writing order. A control's two-way binding is committed before
its handler starts, so the handler observes the new state. Programmatic writes
do not dispatch user events.

A handler may throw. One that awaits says what its event does when it comes
again while it runs - `Button("Load", policy: .ignoreWhileRunning) { … }` - and continues on
StateUI's UI isolation domain after each suspension. An uncaught error is
reported through the host rather than being discarded.
[Concurrency](concurrency.md#when-the-event-comes-again) defines the execution
model.

## Gestures

Gestures attach to any `View`, including a container used as one interactive
row. Configuration belongs to the same modifier as its handler, so no
half-configured recognizer remains in the tree.

### Tap and swipe

```swift
enum Route: Hashable { case details, next }
@State private var path: [Route] = []

HStack {
    Text("Open details")
}
.padding(12)
.onTapped { path.append(.details) }
.onSwiped(directions: [.left, .right], threshold: 40) { direction in
    if direction == .left {
        path.append(.next)
    }
}
```

A single tap is pressed as a button is, on every platform: the view is
pressed while the finger or the pointer stands over it - out as it leaves, in
again as it comes back - and taps where it lets go over the view; let go
away, or taken by a scroll around it or the view's own drag, it taps nothing.
A style shows the press with `.controlState(.pressed)`:

```swift
Style<ZStack>()
    .controlState(.pressed) { $0.background(.lightGray) }
```

Use `onTapped(count:_:)` for a double or higher tap, which keeps the
platform's own run of taps. A swipe handler receives the one dominant
`ScreenDirection`; the `ScreenDirections` on the modifier say which directions
are recognized.

A view that answers a tap is a button to assistive technology. The platform's
accessibility press runs the same handler a tap runs, so a screen reader or an
automation script activates the row without a pointer. Give such a view an
`accessibilityLabel` so the button has a name.

### Long press

```swift
import StateUI

struct PhotoCard: View {
    @State private var selected = false
    @State private var showsActions = false

    var body: some View {
        VStack {
            Text(selected ? "Selected" : "Long press to select")
                .onTapped { selected = false }
                .onLongPressed { selected = true }
            Text("Press a little longer for its actions")
                .onLongPressed(minimum: .milliseconds(800)) { showsActions = true }
        }
        .padding(12)
    }
}
```

A long press answers once a press has stood still as long as the platform's
own, or as long as `onLongPressed(minimum:_:)` asks. Its release is no tap,
and it drags nothing. A press the view drags first is no long press.

Android and Windows keep the system's own time, whatever a view asks, and
Windows tells a long press of a finger or a pen, not of a mouse button; on Android a
control that takes its own press - a slider, a scroller, a list - hears no
long press. The control dictionary says it member by member.

### Pan, pinch and rotation

A continuous gesture reports where it stands since it began: `PanUpdate` its
phase and how far it has gone (`total`), `PinchUpdate.scale` how far the fingers have
spread, and `RotationUpdate.angle` how far they have turned, in degrees
clockwise. A handler keeps what it held when the gesture began and applies
the gesture to that:

```swift
@State private var x = 0.0
@State private var moved = 0.0
@State private var scale = 1.0
@State private var scaled = 1.0
@State private var angle = 0.0
@State private var turned = 0.0

Rectangle()
    .fill(.cornflowerBlue)
    .translationX(x)
    .scale(scale)
    .rotation(angle)
    .onPanUpdated { update in
        if update.phase == .began { moved = x }
        x = moved + update.total.x
    }
    .onPinchUpdated { update in
        if update.phase == .began { scaled = scale }
        scale = scaled * update.scale
    }
    .onRotationUpdated { update in
        if update.phase == .began { turned = angle }
        angle = turned + update.angle
    }
```

A view drawn away from where it was laid out - moved, turned or sized - takes
input where it is drawn, on every host: a tap on a turned card's corner is
the card's, and a tap where its frame lies and nothing is drawn is nobody's
(the Gallery's Drawn away sample). A control a platform tracks itself keeps
the platform's own tracking: a button of the Mac's is found where it is drawn
and follows its click by the frame it was laid out in.

Each report also says how fast the gesture goes, a second - `velocity`, a
`Point`, for a pan, and for a pinch's scale and a rotation's angle a number -
nought as it begins and, at its end, as fast as it lifted, beside where it
reached. A cubic-out movement sets out three times as fast as it averages, so
one a third of that speed's way long goes on at the hand's speed and slows to
rest:

```swift
@State private var x = 0.0

Rectangle()
    .fill(.cornflowerBlue)
    .translationX($x)
    .onPanUpdated { update in
        switch update.phase {
        case .changed:
            try $x.motionChannel?.move(to: update.total.x, .none)
        case .ended:
            let rest = update.total.x + update.velocity.x * 0.9 / 3
            try $x.motionChannel?.move(to: rest, .eased(.milliseconds(900)))
        default:
            break
        }
    }
```

### The hand moving a state

A handler hears a gesture; an `.interaction(_:)` gives a state to the hand.
The hand - a finger or a pointer dragged, a trackpad's two fingers, a wheel -
moves a number of the state on the display's own frames, with no handler run
and no view built: whatever shows the state follows the hand, and a write of
the program travels on the same value, so a panel sent somewhere by a button
and caught on its way goes on from where the hand took it:

```swift
struct Panel: View {
    @State private var offset = 0.0

    var body: some View {
        VStack {
            Rectangle()
                .fill(.cornflowerBlue)
                .width(100)
                .height(80)
                .translationX($offset)
                .interaction(
                    .value($offset, gesture: .translation(.horizontal))
                        .range(0...240)
                        .snaps([120])
                        .release(.projected(.spring())))

            Button("Middle") { offset = 120 }
            Button("Start") { offset = 0 }
        }
        .motionLaw(.spring(), for: $offset)
    }
}
```

An `Interaction` names the number and the gesture - for a state of several
numbers the number is its field (`.value($table.zoom, gesture: .magnification)`);
`.range(_:)` says how far the hand may take it - less and less
past an end - `.snaps(_:)` where it may rest, the ends of its range among
them, and `.release(_:)` how it goes on let go: thrown on to the snap nearest
where the throw would end (`.projected(_:)`), onto the nearest
(`.nearest(_:)`), or left where the hand left it (`.stay`). A value grows as
the hand moves right or down, a point a point unless the gesture's `unit:` says
otherwise. Two fingers move a value by `.magnification` or
`.rotation(degreesPerUnit:)`, and several values moved at once are
`Interaction.simultaneous(_:)`. A write of the program to a value the hand
holds takes it from the hand, unless the interaction says
`.programWrites(.deferLatest)`. A [custom `Layout`](layout.md#custom-layout)
takes the same declaration for its parameters, and measures the view in front
for the hand's unit (`.frontItem`).

The state need not be drawn: `.interaction(.value($turn, gesture:
.translation(.horizontal)).release(.stay))` moves a state an engine follows,
left where the hand leaves it.

### The hand on a view itself

An interaction also says what the hand does to the view itself, which moves
no state: the view is drawn off the place its layout gives it while the hand
is on it, and where its layout puts it again once the hand is gone.

A press is watched, not taken - a tap, a scroll and a drag go on as they
would. `.press(values:_:)` hands its effect a `PressUpdate` on every frame
the press moved - where it stands in the view (`at`), where about the
view's middle from -1 to 1 (`normalizedLocation`), how far it has gone
(`total`) and how fast (`velocity`) - and draws the view by the
`PresentationOffset` the effect answers: moved, turned and scaled about its
middle. Of the answer only the numbers `values` names are kept, a
`PresentationValues` - `.translation`, `.rotation`, `.scale`, or `.all`. The
effect writes no state; everything it is handed is measured in the view as
its layout places it, so moving the view moves nothing it reads.
`.elasticPress()` is the press most views want: grown a little wherever the
finger goes down, pulled toward it as a band stretched - quickly at first,
less and less toward the view's edge - and stretched the way it is pulled,
wider as the finger goes across, taller as it goes down. It comes after the
finger on a spring of its own, so nothing jumps.

```swift
struct Cards: View {
    var body: some View {
        VStack {
            // Tilts toward the side it is pressed on, and shrinks a little.
            Rectangle()
                .fill(.cornflowerBlue)
                .height(80)
                .interaction(.press(values: [.rotation, .scale]) { press in
                    PresentationOffset(rotation: press.normalizedLocation.x * 4, scaleX: 0.97, scaleY: 0.97)
                })

            // Grown under the finger, pulled toward it and stretched the way it is pulled.
            Rectangle()
                .fill(.tomato)
                .height(80)
                .interaction(.elasticPress(maximumOffset: 8, scale: 1.02, maximumScale: 1.06))
        }
        .spacing(12)
    }
}
```

A press with an effect of its own is drawn at once, and comes back at once
when it lifts. A view that is a body of its layout -
`.layoutBody(.followsLayout())` - is carried by such a press as by any move
of its place: it lags behind the finger and springs back.

`.drag(_:begins:)` gives the view to the hand: it stays under the hand along
its `Orientations` - `.horizontal`, `.vertical` or `.all` - over what stands
beside it, and goes back to its place let go: as a body where it is one
(`.layoutBody(_:)`, or its layout's `.layoutBodies(_:)`), at once where it
is none. `begins:` is a `DragStart`:
`.immediately` as soon as the press moves; `.longPress` once it has stood
still a long press's time; `.directional` once its first move goes the
drag's one axis - a first move across is left to whatever stands behind the
view, a scroller or a layout the hand moves. Once the drag has begun, the
press is the drag's: let go - moved or not - the view taps nothing, so a card
lifted by a long press and put down where it stood is not opened.

```swift
struct Shelf: View {
    var body: some View {
        HStack {
            // Lifted up or down by the hand; a move sideways scrolls the shelf.
            ForEach(["Mural", "Nebula", "Ridge"]) { name in
                Text(name)
                    .padding(16)
                    .interaction(.drag(.vertical, begins: .directional))
            }
        }
        .spacing(12)
    }
}
```

`.dismissal(directions:threshold:motionLaw:)` on a drag lets the view go for
good. Let go past `threshold` points one of its `directions` - or thrown
that far, as `motion` carries a throw, a spring unless said - it flies on out
of the room that holds it, and `.onDismissed` runs once it has left, given a
`Dismissal`: the way it went and the hand's speed. The handler removes what
the view shows, and the views beside it close up. A view no handler removes
comes back to its place - after a handler that awaits has ended, so
`.onDismissed(policy:)` may ask before it removes. A press on a view on its
way out catches it.

```swift
struct Reminders: View {
    @State private var notes = ["Milk", "Call Ada", "Tickets"]

    var body: some View {
        VStack {
            ForEach(notes) { note in
                Text(note)
                    .padding(16)
                    // Thrown eighty points to either side, the note leaves the stack.
                    .interaction(.drag(.horizontal).dismissal(directions: [.left, .right], threshold: 80))
                    .onDismissed { _ in notes.removeAll { $0 == note } }
            }
        }
        .spacing(8)
    }
}
```

A press, a drag and values stand together in one
`Interaction.simultaneous(_:)`. In a [custom `Layout`](layout.md#custom-layout),
`.onItemDragUpdated` reports a drag of an individual view and
`.onItemDismissed` reports an item thrown out of the layout.

### A gesture taken away

A gesture ends when the hand lets go - or when it is taken away: a call
arrives, a system gesture takes the touch, a scroller around the view
begins to scroll, the view is disabled or shrunk to nothing under the hand.
A gesture taken away is no letting go, on every platform:

| What the hand had | Taken away |
| --- | --- |
| a press | no tap, no click; its pressed look and its `.press` effect let go |
| a pan | `onPanUpdated` hears `.cancelled`, with no speed; never a swipe |
| a pinch, a rotation | ends as `.cancelled`, with no speed |
| a value (`.value`) | no throw: it comes to rest where it was bound, by its `.release` |
| a view (`.drag`) | back at its place; never a dismissal, however far it was taken |

It is told once, and nothing more of that touch reaches the view. A handler
that moved something by a pan puts it back on `.cancelled`:

```swift
struct Drawer: View {
    @State private var pulled = 0.0

    var body: some View {
        Rectangle()
            .fill(.steelBlue)
            .height(120)
            .translationY($pulled)
            .onPanUpdated { update in
                switch update.phase {
                case .began, .changed: pulled = update.total.y
                case .ended: pulled = update.total.y > 60 ? 120 : 0
                case .cancelled: pulled = 0
                }
            }
    }
}
```

### Pointer

Pointer handlers cover enter, exit, move, press, and release. Coordinate
payloads are in the view's own space. A touch-only host may never report a
pointer hover; application behavior must not depend on hover as its sole route.

### Drag and drop

Set the payload before the gesture. Use the start event to update feedback.

```swift
@State var enabled = true
@State var status = "Ready"
VStack {
    Toggle("Allow dragging", isOn: $enabled)
    Text("Note").dragText("Note").isDraggable($enabled)
        .onDragStarting { status = "Dragging" }
        .onDragEnded { status = "Ready" }
    Text(status)
}
```

A drag can offer text to other views and applications:

```swift
struct Item {
    let id: String
    let title: String
}

let item = Item(id: "note-1", title: "Shopping")
@State private var dragging: String? = nil
@State private var highlighted = false
func receive(_ text: String) {}

Text(item.title)
    .dragText(item.id)
    .onDragEnded { dragging = nil }

ZStack { Text("Drop here") }
    .onDropped { text in receive(text) }
    .onDragEntered { highlighted = true }
    .onDragExited { highlighted = false }
```

The payload is declared before the native drag starts. A start handler may
react to the drag but cannot asynchronously replace what the current drag
carries. On a touch screen the drag begins once the finger has held the view a
moment, as the platform's own drags do.

A local drag carries a Swift value between a view and its surrounding surface. Keep a
`LocalDrag<Value>` in state, attach `.dragValue(_:in:)` to the source, and receive it
on the surrounding `ZStack` with `.onLocalDropUpdated(in:_:)`, whose handler takes one
`LocalDropUpdate`: the `value` carried, the drag's `phase`, where it is - `at`,
measured from the surface's top left - and the surface's `layoutDirection`, which lets
a row place an item in reading order. Preview while the phase is `.changed`, commit on
`.ended` and clear the preview on `.cancelled`. A release outside the surface cancels
the drag. The payload stays in this application.

Use `.onLocalDrop(in:proposing:preview:perform:)` when release must
match a preview. Propose a comparable operation, or nil to refuse.
The surface evaluates it again on release and clears the preview before
performing a still-matching operation. Replacing the area or removing the
surface clears its preview and refusal. Include the identity of the target
in the operation when a reorder could change what the same index means. Where the proposal
is nil, the platform's own drag shows the refusal - the no-drop cursor in a browser and on
Windows, the forbidden mark on iOS - a turn after the drag reaches the point; GTK shows its
no-drop cursor once the drag moves again after it; on a Mac the picture slides back as a
refused drag is let go, and Android marks none. A release there performs nothing, as the proposal decides. A surface takes one drop: declared twice on one
ZStack, the later declaration owns it, the earlier is left out, and the
library says so (`UNSUPPORTED_CONTEXT`). Give each area a ZStack of its own
around its sources.

Use `frameKey(_:)` when a layout role must stay independent of a
view's identity. The nearest `onFramesChanged(for:)` owner for the key
type receives a `FrameSet` in its own coordinates. Its subscript reads
the full layout rectangle. `visible(_:)` intersects it with the owner
and intervening clipping containers. Use `contains(_:in:)` for a local
drop point. The revision changes when the set changes, including when a
new view takes a key. An absent, duplicate or unmeasured key cannot be
a target. These are layout coordinates before drawing transforms.

```swift listing LocalDropSample
// Sources/Samples/Gestures/LocalDropSample.swift
enum LabelName: String, CaseIterable { case red = "Red", green = "Green", blue = "Blue" }

@State private var area = LocalDrag<LabelName>()
@State private var labels = LabelName.allCases
private struct Move: Equatable {
    let label: LabelName
    let destination: LabelName
}
@State private var target: Move?
@State private var frames: FrameSet<LabelName>?

var body: some View {
    VStack {
        Text("Drag a label onto another to move it there.")
        ZStack {
            HStack {
                ForEach(labels, id: \.self) { label in
                    ZStack { Text(label.rawValue) }
                        .width(80).height(48)
                        .stroke(label == target?.destination ? Palette.accent : Palette.outline)
                        .lineWidth(2)
                        .frameKey(label)
                        .dragValue(label, in: area)
                }
            }
            .spacing(0)
        }
        .width(240).height(48)
        .onFramesChanged(for: LabelName.self) { frames = $0 }
        .onLocalDrop(in: area, proposing: proposal, preview: $target, perform: move)
        Button("Restore order") { labels = LabelName.allCases }
            .isEnabled(labels != LabelName.allCases)
    }
    .spacing(12)
}

private func proposal(_ drop: LocalDropUpdate<LabelName>) -> Move? {
    guard let destination = labels.first(where: { frames?.contains(drop.at, in: $0) == true }),
          destination != drop.value, labels.contains(drop.value) else { return nil }
    return Move(label: drop.value, destination: destination)
}

private func move(_ action: Move) {
    guard let from = labels.firstIndex(of: action.label),
          let place = labels.firstIndex(of: action.destination) else { return }
    var order = labels
    order.insert(order.remove(at: from), at: place)
    labels = order
}
```

Files dragged from the system - from a file manager, another application, the
desktop - land on a view through `onDropped(files:)`, as `ChosenFile`s of the
kinds it lists, an empty list taking any file:

```swift
@State private var report = ""

ZStack { Text("Drop a report here") }
    .onDropped(files: [FileType("Text", extensions: ["txt", "md"])], policy: .waitForPrevious) { files in
        report = String(decoding: try await files[0].read(), as: UTF8.self)
    }
```

A view may take words and files both; `onDragEntered` and `onDragExited` serve
either. Files of other kinds are not taken, and a drop holding none of the
view's kinds is heard by nobody. A dropped file reads and launches as one the
user opened ([Files and links](#files-and-links)).

Gesture availability and host tests are tracked in
[Platform contract](../platform-contract.md).

## A handle on a control

A `Control<Target>` is a handle a view keeps for one of its controls, to call what that control can do. It is kept
in a state and pinned on the control with `.control(_:)`:

```swift
struct NameForm: View {
    @State private var name = ""
    @State private var editor = Control<TextField>()
    @State private var said = ""

    var body: some View {
        VStack {
            TextField($name).control(editor)
            Button("Edit", policy: .ignoreWhileRunning) {
                said = try await editor.focus() ? "Ready to type" : "Focus declined"
            }
            Text(said)
        }
    }
}
```

The state keeps the handle while the view stands, so every build pins the same one. A child is handed it as a plain
property and calls through it; a model may keep one beside its state:

```swift
struct EditButton: View {
    let field: Control<TextField>

    var body: some View {
        Button("Edit", policy: .ignoreWhileRunning) { _ = try await field.focus() }
    }
}
```

The type parameter is the control's, so a handle offers only what that control can do: `focus()` exists on the
handle of a control that takes the keyboard - a field, a button, a list - never on a text or a stack. It answers
`true` when the control took the focus and `false` when it refused; a refusal is an answer, not an error. The focus
is put in the control's own window; whether a window standing behind comes to the front with it is the platform's -
Windows brings it forward, macOS, iPadOS and GNOME leave it where it stands, its field holding the keyboard for when
the user turns to it.

| A handle on | Offers |
|---|---|
| a control that takes the keyboard | `focus()`, `unfocus()` |
| any view | `presentationSample()` - how it stands on the page now; `presentationChange { … }` - writes, and what to await of the movement they start under it |
| a list, `Control<ItemsView<ID>>` | `scroll(to:alignment:)` |
| a map, `Control<Map>` | `show(_:)` |
| a web view, `Control<WebView>` | `goBack()`, `goForward()`, `reload()`, `evaluateJavaScript(_:)` |
| a control of the application's own | what the application writes over `call(_:_:)` |

A list's handle names an item as the list's own items are named, in view or not:

```swift
struct NumberList: View {
    @State private var list = Control<ItemsView<Int>>()

    var body: some View {
        VStack {
            Button("Row 500", policy: .cancelPrevious) {
                try await list.scroll(to: 500, alignment: .start)
            }
            ItemsView(0..<1_000) { Text("Row \($0)") }.control(list).height(260)
        }
    }
}
```

The item is looked for in the list standing now; one it does not hold throws `StateUIError.noItem`. The call
returns once the item stands where it was asked, its row built, so the handler's next line finds it - a field in it
takes `focus()` at once. A later scroll, the user moving the list, or the item or the list leaving ends it first, and
the call throws `CancellationError`, which ends the handler quietly. Every one of
these goes through `call(_:_:)`, which takes an act of the control's contract and its arguments and answers as the
act declares; an act the pinned control does not take throws `StateUIError.notAnAct`, and nothing is sent.

A handle is for one control, and a call says plainly when it has none to reach:

| The handle is pinned on | A call |
|---|---|
| no view - `.control(_:)` not written, the view not shown yet, gone, or given another handle | throws `StateUIError.controlOnNoView`; nothing is sent |
| one view | is performed on that control |
| several views | throws `StateUIError.controlOnSeveralViews`; nothing is sent. The views stay as they are, and the slip is said once as they are shown |

Giving a standing control another handle moves the answer to the new one: the first is on no view from that render
on. Two fields may show one text, each with a handle of its own - the text is shared, the handles are not. `.id(...)`
and `.control(...)` are used together, because they answer different questions: identity says which element
continues, the handle says where a call goes.

`window.hideOnScreenKeyboard()` dismisses whichever text input in the window
owns the on-screen keyboard when the application does not hold that control's
handle.

## Dialogs

Dialogs are sequential host actions rather than tree nodes, asked of the window
a view stands in - the session it reads with `@Environment(\.window)`:

```swift
@Environment(\.window) private var window
@State private var drafts = ["Plans"]

Button("Delete", policy: .ignoreWhileRunning) {
    let confirmed = try await window.confirm(
        "Delete draft?",
        message: "This cannot be undone",
        accept: "Delete",
        cancel: "Keep")

    if confirmed { drafts.removeAll() }
}
```

StateUI also provides a one-button `alert`, a `chooseAction` that returns the
action chosen - one of the values it offers, or `nil` for its cancel - and a
prompt that returns typed text or `nil` on cancellation. An accepted empty
prompt is `""`, distinct from cancellation. Every question takes the same
words: a title, a `message` under it where one is given, and its buttons'
captions. A caption left unnamed says the system's own word, in the user's
language - "OK", "Cancel" - and a button that does something reads best named
for what it does, as `accept: "Delete"` above:

```swift
enum Share: CaseIterable {
    case mail, messages, delete

    var title: String {
        switch self {
        case .mail: "Mail"
        case .messages: "Messages"
        case .delete: "Delete"
        }
    }
}

@Environment(\.window) private var window
@State private var drafts = ["Plans"]

let choice = try await window.chooseAction(
    "Share via", among: Share.allCases, caption: \.title, destructive: .delete)
if choice == .delete { drafts.removeAll() }
```

The host presents a dialog over the window that asked, on the page it shows,
including the top modal page; a view outside every window asks in the window
the user is in. Dialogs show one at a time, in the order asked; one asked while
another is up waits until that one is answered, and one whose window closed
meanwhile is answered as if the user dismissed it.

## Files and links

### Update a selected document

`ChosenFile.replaceContents(_:)` asks the provider to replace the bytes of a
file chosen in this session. Keep the document ID, edit revision and bytes
together when you start. Only mark that revision saved. Ignore a late result
after switching or closing the document. For a new destination, use
`window.saveFile(_:name:types:)`. A browser download exports a copy.

```swift
import StateUI

struct Draft: View {
    @State private var document: ChosenFile?
    @State private var text = ""
    @State private var revision = 0
    @State private var savedRevision: Int?
    @State private var writing = false
    @Environment(\.window) private var window

    var body: some View {
        VStack {
            TextEditor($text).onTextChanged { _ in revision += 1 }
            Button("Save as", policy: .ignoreWhileRunning, action: saveAs)
                .isEnabled(!writing)
            Button("Save", policy: .ignoreWhileRunning, action: save)
                .isEnabled(!writing && document != nil && revision != savedRevision)
        }
    }

    private func saveAs() async throws {
        writing = true
        defer { writing = false }
        let edit = revision
        if let file = try await window.saveFile(Array(text.utf8), name: "Draft.txt") {
            document = file
            savedRevision = edit
        }
    }

    private func save() async throws {
        guard let file = document else { return }
        writing = true
        defer { writing = false }
        let edit = revision
        do {
            try await file.replaceContents(Array(text.utf8))
        } catch DocumentWriteError.unsupported {
            // The provider only exports: the next save chooses a destination.
            if document == file { document = nil }
            return
        }
        try Task.checkCancellation()
        if document == file { savedRevision = edit }
    }
}
```

`DocumentWriteError` distinguishes read-only access (`readOnly`), lost
access (`accessLost`), export-only destinations (`unsupported`), a concurrent
write to the same address (`conflict`) and failure before writing (`failed`).
When the provider cannot confirm the result (`outcomeUnknown`), verify the
destination before retrying. A browser only exports: there `replaceContents`
throws `unsupported` for every file, and the example lets the next save choose
a destination.

The `conflict` check covers `replaceContents` calls in the current session: a
write whose caller stopped waiting - its window closed - still runs to the
provider's answer, and the file takes no other `replaceContents` until then. A
save dialog's write is not checked against them, so the example keeps both
saves behind one gate (`writing`). Nothing detects edits made by another
application. A file chosen in an earlier run of the application is not held:
its write fails with `accessLost` until the user chooses it again.


The dialogs that open and save files are dialogs too, a window's and awaited the
same way; launching an address is the application's:

```swift
struct ReportPage: View {
    @Environment(\.window) private var window
    @Environment(\.application) private var application
    @State private var report = "<h1>Report</h1>"
    @State private var opened = ""

    var body: some View {
        VStack {
            Button("Save report…", policy: .ignoreWhileRunning) {
                let page = FileType("HTML page", extensions: ["html"])
                let saved = try await window.saveFile(
                    Array(report.utf8), name: "Report", types: [page])
                if let saved { try await saved.launch() }
            }
            Button("Open…", policy: .ignoreWhileRunning) {
                guard let file = try await window.openFile() else { return }
                opened = String(decoding: try await file.read(), as: UTF8.self)
            }
            Button("Help", policy: .ignoreWhileRunning) {
                try await application.launch("https://www.swift.org")
            }
        }
    }
}
```

`window.openFile` answers the `ChosenFile` the user picked, or `nil` on
cancellation; `window.openFiles` answers as many as they pick, none on
cancellation. A `FileType` gives a kind of file its caption and extensions;
the dialog that opens shows only those kinds, the one that saves offers them
with the first chosen. No kind means any file.

`window.saveFile` takes the contents first and writes them where the user
says, answering the file saved or `nil`. Its name gains the first kind's
extension where it ends in none of theirs. A browser with no save dialog
downloads the file instead, and the call answers it at once.

A `ChosenFile` shows only its `name`. Where it stands belongs to the platform -
a path, a document's address, a browser's file - so the application reads it
with `read()` and hands it to the system with `launch()`, which opens it in
the application the system gives its kind. `application.launch` does the same for an
address. Both answer whether an application took it. A chosen file stays good
while the application runs.

`read(atMost:)` reads no more than so many bytes from the file's start, so a
file longer than the application takes is never read whole - one byte past
the limit is enough to tell it is too long:

```swift
struct NotePage: View {
    @Environment(\.window) private var window
    @State private var note = ""

    var body: some View {
        Button("Open a note…", policy: .ignoreWhileRunning) {
            guard let file = try await window.openFile() else { return }
            let start = try await file.read(atMost: 1025)
            note = start.count > 1024
                ? "\(file.name) is longer than 1 KB"
                : String(decoding: start, as: UTF8.self)
        }
    }
}
```

## The clipboard

The system's clipboard is the application's `clipboard`, a `Clipboard`: `write(_:)` puts
words on it in place of what it held, and `read()` reads the words it holds,
`nil` where it holds none.

```swift
struct LinkRow: View {
    @Environment(\.application) private var application
    let link: String

    var body: some View {
        HStack {
            Text(link)
            Button("Copy", policy: .ignoreWhileRunning) {
                try await application.clipboard.write(link)
            }
        }
    }
}
```

A platform may ask the user before the application reads what another
application put there - iOS and a browser do. A browser's read throws where
the user refuses, and a page served over plain http has no clipboard. Android
lets only the window in focus read it: a read from elsewhere throws.

## Sharing

A window offers what the user shares to the platform's share sheet:
`share(text:)`, `share(address:)`, or both together with `share(text:address:)`. The
call answers whether the user shared it, `false` where they cancelled.

```swift
struct TalkPage: View {
    @Environment(\.window) private var window
    let talk = "https://www.swift.org"

    var body: some View {
        Button("Share the talk", policy: .ignoreWhileRunning) {
            try await window.share(text: "The talk I mentioned", address: talk)
        }
    }
}
```

GNOME offers an application no share sheet, and a browser may have none:
there the call throws with that reason.

## Requests to a server

`application.send` sends an `HTTPRequest` through the platform's own
networking - its certificates, proxy and network rules hold - and answers
the server's `HTTPResponse`: its `status`, its `headers` by name and its
`body`, `text` reading the body as UTF-8.

```swift
struct WeatherPage: View {
    @Environment(\.application) private var application
    @State private var said = "Ask for the weather"

    var body: some View {
        VStack {
            Button("Weather", policy: .cancelPrevious) {
                let response = try await application.send(HTTPRequest(
                    "https://api.open-meteo.com/v1/forecast?latitude=50.06&longitude=19.94&current=temperature_2m"))
                said = response.status == 200 ? response.text : "The server answered \(response.status)"
            }
            Text(said)
        }
    }
}
```

Any status is an answer - a 404 is the server's word; what throws is no
answer at all: no connection, no server, an address the platform cannot
read. A request carries a method - an `HTTPMethod`, `.get` unless said -
headers and a body (`HTTPRequest(address, method: .post, headers:, body:)`),
and a header's name is read in any case (`response.header("Content-Type")`).
Named methods use their standard uppercase tokens; a custom method such as
`HTTPMethod("ReadRecord")` preserves its case, which is part of its identity.
The host hands the method to its platform's networking, which may refuse
it, and the request then fails with that reason: Android Views sends
OPTIONS, GET, HEAD, POST, PUT, DELETE, TRACE and PATCH only, and a page on
the Web cannot send CONNECT, TRACE or TRACK.

Response headers are the combined view exposed by the platform's networking,
with lowercase names. The provider can combine or filter fields, and each
value stays intact, including any commas it contains. On the Web, the
browser filters fields such as `Set-Cookie`. The platform's session manages
cookies, so a session a server opens holds for the requests after it.
Constructing an `HTTPResponse` from a dictionary combines names that differ
only in case in the UTF-8 order of their original names.

A request ends with the run that sent
it: under `.cancelPrevious` the next tap stops the one under way, and a page
left stops its own
([Concurrency](concurrency.md#when-the-event-comes-again)).

An address names its scheme. On the Web an address with none stands on the
page's own, and the browser's rules for another site's answers hold. An
Android application declares
`<uses-permission android:name="android.permission.INTERNET" />` in its
manifest, and a plain `http:` address there needs its leave too.

## Host-extension actions

An application reaches its own host code through acts it declares in a tier
the application wears - an `ApplicationTier` - each with the types of its
arguments and its answer:

```swift
enum NotesContract: ApplicationTier {
    static let name = "Notes"

    static let exportDocument = ElementAct<Self, String, String>("exportDocument")

    static let members: [any ContractMember] = [exportDocument]
}

@Environment(\.application) var application
@State var location = ""

Button("Export", policy: .ignoreWhileRunning) {
    location = try await application.call(NotesContract.exportDocument, "draft-7")
}
```

`application.call` hands the act the arguments its contract declares, waits for the
answer it declares, and throws `StateUIError` - `.notPerformed(act:reason:)` on
a host failure, `.unreadableAnswer(act:answered:declared:)` on an answer of
another shape. Each reason is a case to tell apart in a `catch` or a `switch`,
which keeps a `default`: a later version may name another. `application.tell` is
fire-and-forget and therefore has no error
result; use it only when no later decision depends on success.

A batch of actions is not a transaction. Use ordinary Swift control flow and
`await` for ordering.

Both halves are always needed: a declaration alone reaches nothing, and a host
refuses by name an act nobody registered.

Each host registers the performer in its head, in Swift, typed by the same
contract the call is written against. An act called through a handle names its
control at argument 0, and the host turns that back into the view its
registration made - so the performer is handed the view itself. The Gallery's
heads register both kinds: [AppKit](../hosts/appkit.md#an-act),
[UIKit](../hosts/uikit.md#an-act), [Android](../hosts/android.md#an-act),
[WinUI](../hosts/winui.md#an-act), [GTK](../hosts/gtk.md#an-act) and
[the Web](../hosts/web.md#acts-and-events).

## Host-extension events

`HostEvents` represents a provider notification with no tree element. The
application declares it in its contract with the types of the values it
carries. A view hears it with `.onHostEvent`, which belongs to the view: it
is subscribed as the view is made and cancelled as it leaves, each raise run
by the handler the last render wrote:

```swift
enum NotesContract: ApplicationTier {
    static let name = "Notes"

    static let importFinished = ElementEvent<Self, String>("importFinished")

    static let members: [any ContractMember] = [importFinished]
}

struct ImportStatus: View {
    @State private var imported = ""

    var body: some View {
        Text(imported)
            .onHostEvent(NotesContract.importFinished) { location in
                imported = location
            }
    }
}
```

A handler that awaits names what a raise does while it runs, as an element's
event does: `.onHostEvent(NotesContract.importFinished, policy: .waitForPrevious) {
location in … }`. Code that no view stands for - an application's model -
subscribes with `HostEvents.on`, which answers the subscription: it is kept -
dropping it is a compiler warning - and cancelled with `cancel()` when its
owner is done, since nothing else ends it.

A raise carrying values of another shape is reported once and reaches no
handler. An ordinary control or gesture event always belongs on its element
instead. Use an application's events only for provider-owned notifications
that genuinely have no element identity.

Each host raises such an event in its head, in Swift -
`StateUIEvents.raise(NotesContract.importFinished, location)` - typed by the
same contract the subscription is written against, from whatever thread the
platform reports on; the subscriptions hear it on the UI thread soon after, in
the order raised. A raise nobody hears is an ordinary one rather than a
failure, so a host wires its sources unconditionally. The head declares what
it raises, `StateUIEvents.declares(NotesContract.importFinished)`, and a
subscription to an event no head declared is said once, as a misspelled name
would be. The Gallery's heads raise the battery's changes:
[AppKit](../hosts/appkit.md#an-event-without-a-control),
[UIKit](../hosts/uikit.md#an-event-without-a-control),
[Android](../hosts/android.md#an-event-without-a-control),
[WinUI](../hosts/winui.md#an-event-without-a-control),
[GTK](../hosts/gtk.md#an-event-without-a-control) and
[the Web](../hosts/web.md#acts-and-events).

## Keyboard shortcuts

A button presses from the keyboard while its window is in front:

```swift
struct Editor: View {
    @State private var saved = 0

    var body: some View {
        HStack {
            Button("Save") { saved += 1 }
                .keyboardShortcut("s")
            Button("Send") { saved += 1 }
                .keyboardShortcut(.return, modifiers: [])
        }
    }
}
```

A shortcut is a `Key` - a character, `"s"`, or one of `.return`, `.escape`,
`.delete`, the arrows and `.f1` to `.f12` - with the keys held with it, or with
none: `keyboardShortcut("1", modifiers: [])` presses a button on the key `1`
alone, except while a field is being typed into, where the `1` is written -
a bare `.space` writes its space there too, and Return ends what was typed.
`.primary` alone is held unless the shortcut says otherwise: Command on Apple's
platforms, Control on Windows, Linux and Android, so one `keyboardShortcut("s")`
is ⌘S on the Mac and Ctrl+S elsewhere; `.shift` and `.alt` add Shift and
Option or Alt. A disabled button's shortcut presses nothing, and a button on
a page out of sight - beneath a stack's top, behind another tab - takes none.

Two controls in one window may state the same shortcut: the one nearest the
keyboard takes it. Two panels each saving their own words with ⌘S save the
panel being typed in, neither knowing of the other:

```swift
struct Panels: View {
    @State private var left = ""
    @State private var right = ""
    @State private var saved: [String] = []

    var body: some View {
        HStack {
            VStack {
                TextEditor($left)
                Button("Save") { saved.append(left) }
                    .keyboardShortcut("s")
            }
            VStack {
                TextEditor($right)
                Button("Save") { saved.append(right) }
                    .keyboardShortcut("s")
            }
        }
    }
}
```

Nearest is the fewest steps from the view holding the keyboard to a view
holding both. The nearest one disabled presses nothing - not the other
panel's; with the keyboard in no view, the first enabled one in reading order takes it.
Two as near the keyboard are said in debug as the key is pressed: which of
them acts is then not yours to choose.

A toggle takes a shortcut the same way and turns as a click turns it, against
what it shows. A bar's item and an entry of a menu bar or of a button's menu
take one too, and the shortcut chooses them as a click does; a menu shows it
beside the entry's words:

```swift
struct Document: View {
    @State private var exported = 0

    var body: some View {
        Text("Exported \(exported) times")
            .contextMenu {
                Button("Export…") { exported += 1 }
                    .keyboardShortcut("e", modifiers: [.primary, .shift])
            }
            .menuBar {
                Menu("File") {
                    Button("Export…") { exported += 1 }
                        .keyboardShortcut("e", modifiers: [.primary, .shift])
                }
                .joins(.file)
            }
            .toolbar {
                Button("Mark") { exported += 1 }
                    .keyboardShortcut("m")
            }
    }
}
```

A context menu's entry only shows its shortcut, telling the user the keys of
the command it repeats; pressing them chooses the menu bar's entry, never the
context menu's.

### A button's role

A role says what a button stands for in its window, and gives it a key:

```swift
struct Rename: View {
    @State private var name = ""
    @State private var renamed = false

    var body: some View {
        VStack {
            TextField($name)
                .onSubmitted { renamed = true }
            HStack {
                Button("Cancel") { name = "" }
                    .role(.cancel)
                Button("Rename") { renamed = true }
                    .role(.primary)
            }
        }
    }
}
```

`.normal`, what a button saying no role is, is an ordinary action: the
platform's plain button, with no key of its own - so `.role(main ? .primary :
.normal)` changes what the button stands for in one spelling. `.primary` is
the window's main action: filled in the platform's accent and pressed by
Return. `.cancel` is the way out, pressed by Escape, and stands as
the platform's plain button. `.destructive` marks an action that destroys
something: its words stand in the platform's color for one - the red its
alerts and menus give such an action. A fill or a color of words the button
is given, by a style or itself, takes the place of its role's, and
`Style<Button>(role:)` styles a role in an application's own look. A
shortcut the button states takes the place of its role's key. Return belongs
to a field being typed into - it ends the words there, and `.onSubmitted`
hears it - so the main action takes Return while no field holds the keyboard
and nothing holding it takes the key first. A focused button presses itself on
Return on Android, Linux, Windows and the Web. A list holding the keyboard
takes Return before the main action on Linux, Windows and the Web - in every
selection, opening the selected item of a list selecting one - and only a
Return the window's shortcuts leave on a Mac, whose window offers them first.

### A button's menu

A button can hold a menu beside its action, written as a menu is, and a menu
the user asks for away from its click - its context menu; a `Menu` is the
button whose click opens it:

```swift
struct Document: View {
    @State private var last = ""

    var body: some View {
        HStack {
            Menu("Share") {
                Button("Mail") { last = "mail" }
                Button("Message") { last = "message" }
            }
            Button("Save") { last = "saved" }
                .menu { Button("Save as…") { last = "saved as" } }
            Button("Open") { last = "opened" }
                .contextMenu { Button("Open recent") { last = "recent" } }
        }
    }
}
```

- A `Menu` in content is the button opening it: a click opens the menu, and an
  arrow pointing down after the words says so. `.showsMenuArrow(false)` takes
  the arrow away - a picture alone opening a menu, `Menu("More") { … }.icon(…)`.
- A `Button` holding a menu splits: its click is its own action, and an arrow
  of its own beside it opens the menu.
- `.contextMenu { }` keeps the click the button's own and opens the menu as
  the user asks for one away from it: the mouse's other button, a finger held
  still, and on a Mac and on GNOME a mouse button held down too. It shows no
  arrow, and a button splitting beside its own menu offers it as well.

A `Menu` has one set of entries. Put more commands inside it. A `Button`
written inside a menu keeps its main action and [groups its other
commands in a submenu](navigation-and-presentation.md#menu-bars-and-context-menus).

A [toolbar](navigation-and-presentation.md#toolbars) button has room for
one menu. A held press opens its `.contextMenu` when it has no `.menu`.
With both modifiers, the toolbar keeps `.menu` and reports the omission.

### A control's own content

A button shows its words, and a picture beside them. Content written in its
initializer, after its action, stands views of your own in their place -
words, pictures, shapes and the layouts holding them - while the button stays
one control: its action, its frame and padding, its focus and its press, and
its name to assistive technology, the words of its initializer:

```swift
struct Settings: View {
    @State private var opened = 0

    var body: some View {
        Button("My account", action: openAccount) {
            HStack {
                VStack {
                    Text("My account")
                    Text("Opened \(opened) times").font(.size(12))
                }
                Spacer()
                Image(.forward)
                    .controlState(.pressed, of: Button.self) { $0.opacity(0.5) }
            }
            .spacing(12)
        }
    }

    private func openAccount() {
        opened += 1
    }
}
```

- The content is the closure after the action. An action written in place
  comes first and the content is named:
  `Button("My account") { opened += 1 } content: { … }`. A button's first
  closure is always its action: a view written there -
  `Button("Open") { Text("Open") }` - is an action whose result the compiler
  warns is unused.
- Words carried from a state are shown by a text of the same state -
  `Button($title, action: open) { Text($title) }` - which follows it as the
  button's name does, with no content made again.
- Content holds passive views. A view that takes input itself - a control, a
  view hearing a gesture, words the user selects - is left out, said once by
  its name; the rest stands.
- A press on the content is the button's, and a screen reader meets the
  button alone, named by its words.
- `.controlState(_:of:)` says how a part looks while the button holding it is
  in a state, on the view or in its style, with no content made again; the
  part's own states stand over it.
- In a menu and on a bar the button shows its label's words and picture: its
  content is not made there.
- The button's look is its style's as before: a flat row writes
  `.background(.transparent).lineWidth(0)`.

A button with a `.menu` beside its action shows content the same way, its
arrow beside the content. A `Menu` - the button whose click only opens a
menu - shows its words and its picture, and holds no content. What the
content shows beyond the words - the value chosen - is told to a screen
reader by `.accessibilityValue`:

```swift
struct Sorting: View {
    @State private var sorting = "Name"

    var body: some View {
        Button("Sort", action: sortNext) {
            HStack {
                Text("Sort")
                Spacer()
                Text($sorting)
                    .controlState(.pressed, of: Button.self) { $0.opacity(0.5) }
            }
            .spacing(12)
        }
        .menu {
            Button("Name") { sorting = "Name" }
            Button("Date") { sorting = "Date" }
        }
        .accessibilityValue($sorting)
    }

    private func sortNext() {
        sorting = sorting == "Name" ? "Date" : "Name"
    }
}
```

A `Toggle` shows content where its words stand, written after `isOn:`, its
switch or its box kept beside it in every form, and its button's face in
`.kind(.button)`. A tap on the content does what a tap on the toggle's words
does on its platform - it turns a box everywhere, and a switch but on
Windows, whose switch says its words over its track. A part follows the
toggle's value with `.on` and `.off`, its `.disabled` state and the pointer
over it, `.hovered`; no platform reports a toggle's press, so a part
following it is said once. Content follows a toggle's words: a toggle of no
words takes none.

```swift
struct Notifications: View {
    @State private var enabled = true

    var body: some View {
        Toggle("Notifications", isOn: $enabled) {
            VStack {
                Text("Notifications")
                Text("Sound and badge")
                    .font(.size(12))
                    .controlState(.off, of: Toggle.self) { $0.opacity(0.4) }
            }
        }
    }
}
```

A `Link` shows content in place of its words the same way, written after its
address: its address and its one opening stay the link's, its words name it
to a screen reader - and changed later, they name it anew and leave the
content standing. Its color and underline are the content's own, written on
its `Text`:

```swift
struct Documentation: View {
    var body: some View {
        Link("Documentation", address: "https://example.com/docs") {
            HStack {
                Text("Documentation").textDecorations(.underline)
                Image(.link)
            }
            .spacing(4)
        }
    }
}
```

### A field's keys

A field the user types into - `TextField`, `SearchField`, `TextEditor` -
hears the keys it names while it holds the keyboard:

```swift
struct Search: View {
    @State private var query = ""
    @State private var row = 0

    var body: some View {
        VStack {
            TextField($query)
                .isTextPredictionEnabled(false)
                .onKeyPressed([.upArrow, .downArrow, .tab, .escape]) { press in
                    switch press.key {
                    case .escape: query = ""
                    case .tab: row += press.modifiers.contains(.shift) ? -1 : 1
                    default: row += press.key == .upArrow ? -1 : 1
                    }
                }
            Text("Row \(row)")
        }
    }
}
```

The field takes a key it names before it types, moves its caret or ends its
words with it, and before a shortcut stating the same key; every other key goes
on as before. A word suggestion the platform shows in the field takes the
arrows and Escape first - on a Mac, after a word is typed - so a field taking
them while its user types says `.isTextPredictionEnabled(false)`. No view
around the field hears its keys, and while no field holds the keyboard no view
hears a key at all: such a key is a shortcut's. A key of
the whole window - Escape going back, F5 refreshing - is a button's or a menu
entry's shortcut, a bare key too: `.keyboardShortcut(.escape, modifiers: [])`.
The handler is handed the key and the keys held with it (`KeyPress`): Shift,
where it was - Tab and Shift-Tab are one key told apart by it. A key held with
the platform's own key or Alt belongs to shortcuts. Besides letters, digits,
Return, Escape, Delete, the arrows and F1 to F12, a field takes Tab, Space,
Home, End, Page Up and Page Down. `.onKeyPressed([.escape], policy:
.ignoreWhileRunning) { _ in try await close() }` takes a handler that awaits.

The arrows and Escape come from a hardware keyboard: an on-screen keyboard has
few such keys, and on Android its first Escape puts it away. While an input
method composes words in the field - choosing a word for Japanese or Chinese -
every key is the method's on a Mac, an iPhone or iPad, Linux and the Web: the
field hears none of them, and a shortcut acts only held with the platform's
own key - Command on a Mac, an iPhone, an iPad and an Apple device's browser,
Control elsewhere - or Alt (Option). A search field
on a page's bar is the bar's own and takes no keys: written with
`.onKeyPressed`, it stands on no bar, which is said in debug - a field that
takes keys stands in the page.

## Tooltips

`tooltip` gives any view words the platform shows beside it while the pointer
rests on it:

```swift
Button {} label: { Label("Delete", icon: "trash.png") }
    .shows(.iconOnly)
    .tooltip("Moves the file to the bin")
```

The Mac, Windows, Linux and the Web show it after their own delay, and Android
after a long press too. An iPhone and an iPad show none, so nothing a view
needs to be used is said only in its tooltip. A tooltip is no
accessible name: a button showing its picture alone is named by its words.

## Accessibility and automation

Accessibility modifiers describe meaning, not test-only metadata:

```swift
Text("Order total")
    .accessibilityLabel("Order total: 42 euros")
    .accessibilityHint("Updates after the cart changes")
    .accessibilityHeading(.h1)
    .accessibilityIdentifier("checkout.total")
```

`accessibilityLabel` states what the element is, `accessibilityHint` explains the
result of interacting with it, and heading level describes document structure.
Use `accessibilityPresence` - `.element`, `.hidden`, or `.hiddenWithContents`
for the view and everything in it - to control exposure only when the
composed semantics require it.

A view composed of parts says what it is and holds with `accessibilityRole`
and `accessibilityValue`, so a screen reader meets one thing where the screen
shows several:

```swift
struct Rating: View {
    @State private var stars = 3

    var body: some View {
        HStack {
            ForEach(1...5) { star in
                Text(star <= stars ? "★" : "☆").onTapped { stars = star }
            }
        }
        .accessibilityLabel("Rating")
        .accessibilityRole(.adjustable)
        .accessibilityValue("\(stars) of 5")
        .onAccessibilityAdjusted { step in
            stars = min(5, max(0, stars + (step == .increment ? 1 : -1)))
        }
        .accessibilityAction("Clear") { stars = 0 }
    }
}
```

A screen reader steps an adjustable view up and down, which
`onAccessibilityAdjusted` hears, and offers the view's actions by their words;
an action is what a user who sees the screen reaches by a gesture or a menu.

A control is its own kind and says its own value already, so the pair belongs
on a layout. VoiceOver and TalkBack offer the actions and the steps; the
platform matrix says where the other readers do. The kinds are those every platform's screen reader names alike:
`.button`, `.toggle`, `.adjustable`, `.link`, `.image` and `.text`.

`accessibilityIdentifier` is an external stable identifier for UI automation. It is not
the tree's `.id`, and assigning one does not change StateUI identity. A view, a
menu's entry, a bar's item and a page arrangement take one; a run of text and a
style do not, as automation never meets a run and a style dresses many controls.

Announce an important asynchronous change that has no visible focused element:

```swift
@Environment(\.application) private var application

try await application.announce("Import complete")
```

Do not announce a tap result the user's focused control already expresses;
screen-reader output is a scarce, interrupting channel.

Every semantic value and action still requires a native mapping. The platform
matrix distinguishes declared API from verified accessibility and interaction
behavior.
