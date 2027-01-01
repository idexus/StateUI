# State and reactivity

Declare a value once with `@State`. You can use that value at two layers
of reactivity, even on the same page. Read it to build a view, or pass
its binding to update a property directly. [Motion](motion-and-channels.md)
works with both.

| You want | Write |
| --- | --- |
| a view that remembers something | [`@State private var count = 0`](#owning-a-value-with-state) |
| a control that changes it | pass a binding, as in `Toggle("Wi-Fi", isOn: $wifi)` |
| words that follow it | [`Text(name)` or `Text($name)`](#selecting-a-reactive-path) |
| a child that edits its parent's value | [`@Binding var name: String`](#borrowing-with-binding), handed `$name` |
| a form over one record | [the record's fields](#editing-a-record-three-ways), `TextField($draft.title)` |
| a model several views share | [a class of `@State` properties](#state-in-a-class), given with [`.environment(model)`](environment.md#providing-an-application-object) |
| a property of an existing `@Observable` model | [`$player.title`](#swift-observation) when `player` is the state |
| a setting kept until the next launch, a theme or a language among them | [`@State(persistentKey: .appearance)`](#persistent-state), under a key you declare |
| a value worked out of others | [`$celsius.convert { … }`](#conversions) for a control, a computed property for a body |
| code run when a value changes | [`.onChanged(value) { old, new in … }`](../interface/composition-and-identity.md#reacting-to-a-changed-value) |

For `@State var name = ""`, the expression `name` gives you a `String`.
`$name` gives you a `Binding<String>` to the same storage. `TextField($name)`
displays and edits the name. `Text($name)` only displays it. Passing
the binding creates no build dependency by itself.

Many properties accept either a value or a binding. A picker's selection
requires a binding. A font's family takes a value.

| A mistake | What you see | Write instead |
| --- | --- | --- |
| a plain property in a shared class | the screen keeps the old value | `@State` on that property |
| reading a slider's value high in the view tree | the surrounding code runs again as you drag | move the read closer to the control or pass a binding such as `.opacity($fade)` |
| `$rows[1]` for a row of a list that reorders | the edit lands on another row | the row's own identity, from [its event](#editing-a-record-three-ways) |
| a write from another thread | it does not compile | [`$state.post(value)`](#writes-from-other-threads) |
| two states kept equal by hand | they drift apart | one state, and a [conversion](#conversions) or a computed property |

## Owning a value with `@State`

A state belongs where its lifetime belongs:

```swift
struct Counter: View {
    @State private var count = 0

    var body: some View {
        HStack {
            Text("Count: \(count)")
            Button("Add") { count += 1 }
        }
    }
}
```

Reading `count` inside the `HStack` makes its content closure a reader.
Changing `count` schedules another build of that content. Reading `count`
later in the button's action creates no build dependency.

StateUI keeps the state's storage while all of these remain true:

- the composed view still has a place in the retained tree;
- its identity still resolves to the same element;
- its composed view type has not changed.

Rebuilding a view creates another Swift value, but StateUI hands its state boxes
the storage held by the preceding value. A handler captured by an earlier build
therefore continues to write the storage read by the current build. Removing
the element ends that lifetime.

One view value placed in two places shares its `@State` between them: the
boxes are what the value holds, so both places keep the one storage, and a
write in either shows in both. Make a value for each place where each is to
count on its own. An `@Environment` of such a value is resolved per place, so
the value may appear twice only under one provider
([environment](environment.md#providing-an-application-object)).

The expression beside a state declaration is evaluated lazily. A newly built
box that adopts existing storage does not evaluate and discard its proposed
initial value. State declared on the `Application` instead lives for the
application process because the application value itself is retained.

## Borrowing with `@Binding`

`@Binding` borrows another owner's value. It does not copy the value or create
another source of truth:

```swift
struct NameEditor: View {
    @Binding var name: String

    var body: some View {
        TextField($name)
    }
}

struct AccountForm: View {
    @State private var name = ""

    var body: some View {
        VStack {
            NameEditor(name: $name)
            Text(name.isEmpty ? "Choose a name" : "Hello, \(name)")
        }
    }
}
```

The projection `$name` is a `Binding<String>`. A borrowed binding projects
itself again, so it can be handed through several composed views without a new
wrapper or adapter.

## Selecting a reactive path

If a value decides which views belong on the page, read it as you build
the page. If a control just needs to keep showing the latest value,
pass a binding. You can do both with the same state.

```swift
struct NamePreview: View {
    @State private var name = ""

    var body: some View {
        VStack {
            TextField($name)
            HStack {
                if name.isEmpty {
                    Text("Enter a name")
                } else {
                    Text($name)
                }
            }
        }
    }
}
```

As you type, the field edits the name and the preview shows it. Why
does the inner stack still rebuild? `if name.isEmpty` reads `name`
to decide which text to show. The outer stack only passes `$name`
to the field, so it has no reason to rebuild for an edit.

If you only want a preview, replace the entire `if` and `else` with
`Text($name)`. Both controls still show the same name. Neither stack
needs to rebuild as you type.

A read anywhere in a build creates a dependency. Moving the read to
a smaller [content closure](../interface/composition-and-identity.md#what-is-built-again)
limits how much code runs again. The platform still measures and draws
the text as needed.

### Choose what depends on the value

| Need | StateUI expression | Cost when written |
| --- | --- | --- |
| Change which views exist or how they're arranged | read the value while building the view | run the readers again and compare the results |
| React to a change from any source | [`.onChanged(value) { old, new in … }`](../interface/composition-and-identity.md#reacting-to-a-changed-value) | the enclosing body or content closure reads `value` |
| Respond to a user action | the control's event, such as `.onToggled { … }` | reading the state in the handler adds no build dependency |
| Give a child access to the same value | pass `$value` to `@Binding` | determined by what the child does with it |
| Give a child one field of a record | pass `$record.field` to `@Binding` | as for a whole state; a child that reads it is built when that field changes |
| Keep a control or property in sync | pass a binding to a control or modifier | update the property directly |
| Run your own calculation as a value moves | [`.engine(sampling:)`](motion-and-channels.md#an-engine-that-samples) | run the engine when the sample changes |
| Derive a value from one or more destinations | [`convert`, or `multi` for several](#conversions) | compute the result when a source changes |
| Let a continuous value make an occasional structural decision | `samples` into ordinary state, or an engine that writes only when a threshold changes | rebuild only for sampled or changed decisions |

A state may use both paths. If a slider takes `$volume` and a caption
reads `volume`, dragging updates the slider directly and rebuilds the
closure that reads `volume`. Give the caption its own closure to keep
that work local, or use `Text($volume.convert { "\(Int($0 * 100))%" })`
to update just its text. A [conversion](#conversions) uses the destination.
To follow an animation as it moves, [sample the current frame](#the-channel-and-sampled-readings).

The host commits a native input report to the binding before invoking the
control's handler, so that handler observes the new value. A program write does
not return as a user event.

## Editing a record: three ways

A control takes a state, `$x`, which the host carries. A record edited field
by field is written one of three ways.

**A value and its fields.** A record kept as a value lends each control one
field of itself: `$draft.title` is a `Binding<String>` to that field. The
control writes the field into the record as it is - its other fields
kept - and no body is built for it.

```swift
struct Draft {
    var title = ""
    var progress = 0.0
}

struct EditorFields: View {
    @Binding var title: String
    @Binding var progress: Double

    var body: some View {
        VStack {
            TextField($title)
            Slider($progress)
            Rectangle().fill(.indigo).height(12).opacity($progress)
        }
    }
}

struct DraftEditor: View {
    @State private var draft = Draft()

    var body: some View {
        VStack {
            EditorFields(title: $draft.title, progress: $draft.progress)
            Button("Start over") { draft = Draft() }
        }
    }
}
```

`EditorFields` borrows two fields and does not know whose they are. The
slider and the bar are handed one field, so they show one value. Writing the
whole record - `draft = Draft()` - reaches every control lent a field of it.

**A class whose fields are states.** Each field is a `@State` of its own, so a
control is handed it whole - `contact.$name` - and the host carries it: typing
writes that field alone, and the field updates in place. A body that read the
field - here the greeting's `contact.name` - is its reader, so it is built
again and the greeting follows; a body that only hands the field on is not.

```swift
@MainActor
final class Contact {
    @State var name = ""
    @State var subscribed = false
}

struct ContactForm: View {
    @State private var contact = Contact()

    var body: some View {
        VStack {
            TextField(contact.$name)
            Toggle(contact.$subscribed)
            Text("Hello, \(contact.name)")
        }
    }
}
```

An array of such objects edits its rows the same way: a row borrows its fields
with `@Binding`, and a keystroke writes that row's state alone. A field given
its first value in `init` is made there, `_title = State(wrappedValue: title)`:
assigning a wrapped property in `init` does not compile.

```swift
@MainActor
final class Todo {
    let id: Int
    @State var title: String
    @State var done = false

    init(id: Int, title: String) {
        self.id = id
        _title = State(wrappedValue: title)
    }
}

struct TodoRow: View {
    @Binding var title: String
    @Binding var done: Bool

    var body: some View {
        HStack {
            Toggle($done)
            TextField($title)
        }
    }
}

struct Checklist: View {
    @State private var todos = [Todo(id: 1, title: "Milk"), Todo(id: 2, title: "Bread")]

    var body: some View {
        VStack {
            ForEach(todos, id: \.id) { todo in
                TodoRow(title: todo.$title, done: todo.$done)
            }
        }
    }
}
```

**A list's row and its event.** A row of a list that reorders or loses rows
while it is edited is found by its identity, not by where it is: each
control is handed its value, and the control's event writes the user's
change into the row of that identity:

```swift
struct Chore {
    let id: Int
    var title: String
    var done = false
}

struct Chores: View {
    @State private var chores = [Chore(id: 1, title: "Milk"), Chore(id: 2, title: "Bread")]

    var body: some View {
        VStack {
            ForEach(chores, id: \.id) { chore in
                HStack {
                    Toggle(chore.done)
                        .onToggled { done in edit(chore.id) { $0.done = done } }
                    TextField(chore.title)
                        .onTextChanged { title in edit(chore.id) { $0.title = title } }
                }
            }
        }
    }

    private func edit(_ id: Int, _ change: (inout Chore) -> Void) {
        if let row = chores.firstIndex(where: { $0.id == id }) { change(&chores[row]) }
    }
}
```

Each change writes the whole array, so the body that read it is built again
and describes the new values; the write stays in the handler, where it can be seen, and finds
its row by identity, not by place.

| | A value and its fields | A class of states | A list's row and its event |
| --- | --- | --- | --- |
| The record | a value, `Codable` and `Equatable` once you say so and its fields are | a class: shared, never copied | a value, found by its identity |
| One keystroke | writes the record once; a body is built only where it read the record or that field | writes that field's state; a body is built only where it read that field | writes the whole list, builds its readers |
| The control's value | carried by the host | carried by the host | described by the body |
| A channel, an animation, an engine on a field | yes | yes | no |
| Suits | a form over one record | a model shared and edited live | a list that reorders while a row is edited |

A value that crosses to the host as it is - text, on or off, a number, a day,
a time, a color - takes either form: `TextField($name)` or
`TextField(name).onTextChanged { … }`. A choice the library translates for the
host - a picker's place in its list, a list's selected items, a tab - takes
the state alone, one field of a record included:
`Picker(sizes, selection: $draft.size)`.

### A field and a position

`$draft.title` and `$levels[1]` are bindings to one property and one position
of a state. Each is a `Binding` of that part's own type, and goes wherever a
binding goes: a control, a driven modifier, a child's `@Binding`, a
conversion, an engine.

- **Who is built again.** A body that reads a field through its binding - a
  child reading its `@Binding var title`, or `$draft.title.wrappedValue` - is
  a reader of that field: it is built again when the title changes and not
  when the progress does. `draft.title`, read off the `@State`, is a read of
  the whole record. Handing `$draft.title` on reads nothing.
- **Every write goes through the owner.** The record is read as it is, the
  field written, and the record put back once. Two controls editing two
  fields keep each other's edits, and what the owner does with a value it
  takes - refusing it, keeping it - it does with the whole record: a record
  refused leaves every field, and every control, where it stood.
- **A position is a place, not a row.** `$rows[1]` is whatever is second:
  after the list reorders it is another row. A write or a post to a position
  its collection no longer has is dropped and said once, and a read answers
  the element as it stood last. A list that reorders while a row is edited
  writes by the row's identity, from the control's event.
- **A binding's own members come first.** A field named as one of them -
  `post`, `convert`, `motionChannel`, `wrappedValue` - is reached by its key
  path: `$feed[dynamicMember: \.post]`. `$feed.post` is the binding's own
  `post(_:)`.

A field is posted to from another thread as a state is - `$levels[1].post(0.5)`
- and a post to the record and a post to its field land in the order posted.

For a model held in state, the two spellings have different owners:

- `profile.$name` is the model property's own state: a control takes it and
  the host carries it;
- `$profile.name` reaches the property through the state that holds the
  model, whichever model that is. It reads, writes and posts. Where the
  model is `@Observable`, the property is heard and a control takes it
  ([Swift Observation](#swift-observation)); nothing says when a property of
  any other object changes, so a control handed that shows the value as it
  was built and writes nothing back.

### A bundle of members

Some values an element takes are one member of several numbers - insets, a
point, a size. A state holds the whole value, a modifier takes it whole, and
one number of it is the state's field:

```swift
@State var room = Insets(12)

VStack {
    Text("Padded").padding($room)
    Slider($room.top)
}
```

A font is the other kind: a bundle of several members - a role, a family, a
size, a weight, attributes - each said or not. A bundle is set whole by a
value, and a member of it that follows a state is named by its label:

```swift
@State var size = 14.0

Text("Preview")
    .font(.title.weight(.semibold))
    .font(size: $size)
```

The label names the member the state is tied to, so the state has one
channel and the member one owner, as with a member that has a modifier of its
own. No state holds a whole bundle: its parts are of unlike kinds and each
may be absent, which is nothing a channel carries.
[A font](../controls/tiers/FontElement.md) lists a font's parts.

### A state an element reads itself

Handing a state to a member never makes the body a reader. A member whose
value the library translates for its host - a picker's place in its list, a
tab, a list's selected items, a stack's pages, a sheet - reads the state as its
element is described, and a write describes that element alone again: the
body that wrote `Picker(sizes, selection: $size)` is not built for a selection. A
registered control of the application's own does the same through its member,
`setValue(TrafficLightContract.signal, whenDescribed: { state.wrappedValue })`.

## State in a class

Mark a model that owns UI state with `@MainActor`. In Swift 6 this lets
the class initialize its `@State` properties on the UI actor. Give each
property that drives the interface its own `@State`. Changing a plain
property such as `cachedInitials` below won't trigger an update.

```swift
@MainActor
final class Profile {
    @State var name = "Guest"
    @State var visits = 0

    var cachedInitials = "G"
}

struct ProfileCard: View {
    @State private var profile = Profile()

    var body: some View {
        VStack {
            TextField(profile.$name)
            Text("\(profile.name) · \(profile.visits) visit(s)")
            Button("Visit") { profile.visits += 1 }
        }
    }
}
```

The view keeps the same `Profile` across rebuilds. The profile owns
`@State var name`, so its binding is `profile.$name`. Type in the field
or press **Visit**. The stack reads both properties to build its caption,
so either change runs the stack's content again. A computed property
creates dependencies on the state it reads, too.

Two views that share the profile see each other's edits. To share it
with a whole branch, [provide it in the environment](environment.md#providing-an-application-object).

Give a wrapped class property its initial value at the declaration, or make
its state in `init` - `_name = State(wrappedValue: name)`, as
[Editing a record](#editing-a-record-three-ways) shows: assigning the wrapped
property there does not compile. A weak or unowned back-reference is a plain
property because Swift does not combine those ownership modifiers with a
property wrapper.

### Swift Observation

If another package gives you an `@Observable` class, keep its instance
in `@State`. Here `player` owns the state wrapper, so start with
`$player` and select the property you need. The result, `$player.title`,
is a `Binding<String>` you can pass to a child or straight to a control.

```swift
import Observation
import StateUI

/// Another package's model.
@MainActor @Observable
final class ExternalPlayer {
    var title = ""
    var progress = 0.0
}

struct PlayerFields: View {
    @Binding var title: String
    @Binding var progress: Double

    var body: some View {
        VStack {
            TextField($title)
            Slider($progress)
        }
    }
}

struct PlayerEditor: View {
    @State private var player = ExternalPlayer()

    var body: some View {
        VStack {
            PlayerFields(title: $player.title, progress: $player.progress)
            Text($player.title)
            Button("Another player") { player = ExternalPlayer() }
        }
    }
}
```

Type a title. The label follows each edit. Now replace `Text($player.title)`
with `Text(player.title)` and try again. The plain read tracks which object
`player` holds. Editing the title on that same object leaves the label
unchanged until something else rebuilds the stack. Press **Another player**
to replace the object and reset both fields.

- **The model's own writes arrive.** While a control, a conversion, an engine
  or a reading body holds a property's binding, StateUI hears that property:
  `player.progress = 0.5`, written by anything, sends the slider there as a
  program's write does. A reader of the title is built again when the title
  changes and not when the progress does. Nothing is heard for a property
  nothing shows.
- **A control's report runs the setter once,** and the control then shows
  what the model kept: a setter that rounds 0.56 to 0.6 leaves the slider at
  0.6. A property the setter changed besides tells its own receivers.
- **Bindings follow the replacement.** After `player = ExternalPlayer()` the
  same bindings edit the new model, the controls show what it holds at
  once, and nothing the old model says afterwards reaches them. A movement
  under way ends `.detached`, and a hand that held the old model's value
  lets go.
- **A conversion of a model's property is the user's to edit, never the
  program's.** `$player.progress.convert { $0 * 100 }` follows the property,
  and a control over one with a `back:` into it writes what the user chose. The
  application's write to the result is refused, because asking about a write
  beforehand would have to write the object: write the property itself.

The model's reads and writes are the UI thread's, as `@MainActor @Observable`
says. A property marked `@ObservationIgnored`, or a getter that reads nothing
observed, tells nobody when it changes: a control handed it shows the value as
built. A model that speaks another way - a delegate, a stream, commands - is
followed by a class of `@State` properties the application writes from it.

## Writes from other threads

A state belongs to the UI thread: a body reads it and a handler writes it on
`MainActor`, and a write from any other thread does not compile. On the UI
thread a handler's lines run with nothing between them, so `count += 1` is one
step. A task off the UI thread posts instead - `$state.post(value)` to replace
the value, `$state.post { … }` to change it - and each post lands in one job on
the UI thread soon after, in the order posted, so tasks counting at once all
count:

```swift
struct DownloadCount: View {
    @State private var completed = 0

    var body: some View {
        Text("Completed: \(completed)")
            .onCreated {
                let completed = $completed
                await withTaskGroup(of: Void.self) { group in
                    for _ in 0..<4 {
                        group.addTask {
                            completed.post { $0 + 1 }
                        }
                    }
                }
            }
    }
}
```

A post is never written at once, not even on the UI thread: it is a message,
and nothing reads it before its job runs. A value posted replaces the changes
waiting before it, so a loop posting ten thousand values costs one write and
one render. What it carries crosses threads, so the value is `Sendable`.

Swift does not allow a property wrapper at file scope. A value with that
lifetime can use the box directly, on the UI thread's actor:

```swift
@MainActor let launchCount = State(0)

@MainActor func countLaunch() -> Int {
    launchCount.wrappedValue += 1
    return launchCount.wrappedValue
}
```

## Persistent state

Persistent state is ordinary state with a stable application key. The host's
store is read as the first state under the key is made, so the kept value is
there for the state's first description, and every change is written back.

```swift
enum Appearance: String, PersistentValue, CaseIterable {
    case system, light, dark

    var title: String {
        switch self {
        case .system: "Follow system"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var theme: Theme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

extension PersistentKey where Value == Appearance {
    static let appearance = PersistentKey("com.example.notes.appearance")
}

struct RootPage: View {
    @State(persistentKey: .appearance) private var appearance = Appearance.system
    @Environment(\.application) private var application

    var body: some View {
        Picker(Appearance.allCases, selection: $appearance) { $0.title }
            .onCreated { application.theme = appearance.theme }
            .onChanged(appearance) { _, chosen in application.theme = chosen.theme }
    }
}
```

**Keeping a choice does not apply it.** The store gives the value back, and your
code hands it to what it changes: here at the start, `.onCreated`, and at each
change, `.onChanged`. Both are on the view every launch shows, not on a settings
page the user may never open. A language is kept the same way:
[A language kept between launches](localization.md#a-language-kept-between-launches).

The declared value is the default when the store has no entry. Nothing lists
the keys in advance: a key is claimed by the first state that uses it, typed
by the value it keeps, and the store is read by its name and that type's
kind. A second state of the same key shares the first's value. If two types
claim one name in a store or in one scene, the first keeps it. The later
state stays local and StateUI reports `CONFLICTING_STATE_KEY`.

Keep stored codes stable when translating a title. Here `system` stays the
same even when “Follow system” changes. If a value returned by the host
cannot be decoded, StateUI reports `UNREADABLE_STATE`. Reading the default
leaves the saved value intact. A subsequent write replaces it. Use a new key
for an incompatible format and migrate the old value explicitly.

`Bool`, `Int`, `Double`, and `String` conform to `PersistentValue`. An enum
whose raw value conforms gains the same representation. Integer settings
keep every digit of an `Int`, including an enum's integer raw value. A
fraction or a value outside the receiving platform's `Int` range reports
`UNREADABLE_STATE`. A read leaves the existing entry untouched.
Larger records belong
in an application-owned, explicitly versioned model rather than being hidden
inside an unversioned settings string.

Several writes to one key before the host drains pending work produce one save
holding the last value. A persistent write is still drained when no body reads
the state; persistence does not depend on description invalidation. Writing the
same value also schedules a save because the host store may not hold it yet.

Kept state lives in the platform's own settings store - `UserDefaults` on
AppKit and UIKit, `SharedPreferences` on Android - on WinUI and GTK, whose
platforms keep no store an application can use, in a file of the host's own,
and on the Web in the browser's storage for the page's site, under the
application's name. An application that keeps something in a file or a
database of its own reads and writes it in its own code and hands the values
to ordinary `@State`.

## State kept with a scene

A `SceneKey` keeps a separate value for each scene session. A restoring host
returns that value with the scene before the scene's first build:

```swift
extension SceneKey where Value == Int {
    static let selectedSection = SceneKey("com.example.notes.selectedSection")
}

struct SceneSidebar: View {
    @State(sceneKey: .selectedSection) private var selectedSection = 0

    var body: some View {
        HStack {
            Button("Previous") {
                selectedSection = max(0, selectedSection - 1)
            }
            Text("Section \(selectedSection)")
            Button("Next") { selectedSection += 1 }
        }
    }
}
```

A scene keeps any `Codable` value, as its JSON text; a kept text that no
longer reads as the key's type - the type changed since - leaves the declared
default. Two declarations of one key inside one scene share its storage. The
same key in another scene names that scene's independent storage. A `sceneKey`
state declared outside a scene is ordinary state because there is no scene
session to claim it. Every host keeps it with the scene's windows
([Restoration](../interface/application-and-sessions.md#restoration)).

Use a `PersistentKey` for one setting shared by the whole application and a
`SceneKey` for state that belongs to a particular restored workspace or
window group.

## Conversions

A conversion derives another state without rebuilding a body. Its result is
worked out from where its sources are GOING - their destinations - once a
write, before anything is shown:

```swift
@State var volume = 0.2
@State var width = 120.0
@State var height = 80.0

VStack {
    Slider($volume.convert { $0 * 100 } back: { $0 / 100 })
        .maximum(100)

    Text($volume.convert { "\(Int($0 * 100))%" })

    Text(.multi($width, $height).convert { width, height in
        "\(Int(width)) × \(Int(height))"
    })
}
```

The result is a state of its own. Shown by a host it has its own motion
channel, and travels under the law declared for it, `.motionLaw(_:for:)` - the
application's unless said - whatever its sources travel under:

```swift
@State var columns = 2.0
@State var cellWidth = 80.0

let width = Binding<Double>.multi($columns, $cellWidth).convert { $0 * $1 }

Rectangle()
    .fill(.cornflowerBlue)
    .height(40)
    .width(width)
    .motionLaw(.spring(), for: width)
```

Writing both sources in one handler works the result out once, from both, and
the rectangle makes one movement to it. The sources stay plain data: showing
the result opens no channel for them. What a conversion does not promise is
`result(t) == f(source(t))` frame by frame - it never reads where a source
is on a frame. A value that must follow the presentation is an
[engine sampling it](#the-channel-and-sampled-readings).

`back` says how a write into the result lands on the source, in the source's
own type: a way back that answers anything else does not compile. It runs for
a write into the result alone - the user's on a control, or the program's
through the derived binding - and never for a frame of animation or a result
published from its sources. The sources take what a value goes back to whole
or not at all, and the control then shows what its sources make of it.
The program's write must be exactly that - `forward(back(value)) == value` -
or it is refused. Without `back` the result is read-only. Showing it is safe.
If an editor tries to change it, its text returns to the value supplied by
the source. That edit or a refused program write reports `STATE_WRITE_REFUSED`.
Supply `back:` for editing, or keep the control read-only.

Use `.multi` for a conversion of two or more states. Two states take a way back
as one does, answering both; three or more have none, and the result is
read-only:

```swift
@State var hours = 1.0
@State var minutes = 30.0

Slider(.multi($hours, $minutes).convert { hours, minutes in
    hours * 60 + minutes
} back: { total in
    ((total / 60).rounded(.down), total.truncatingRemainder(dividingBy: 60))
})
.maximum(600)
```

A conversion's arithmetic reads its arguments and nothing else, and writes
nothing: a state written or an act sent inside it is refused. Each view
writing a conversion keeps its own derived state, even where two views convert
one source on one line, and lets it go when it leaves.

Conversions take bindings as sources - a state, or one field of it:
`$draft.progress.convert { $0 * 100 }` is worked out again when the progress
changes and not when the title does. A way back into two fields of one record
writes the record once.

## The channel and sampled readings

Set a slider's target to 100%. While the thumb moves, the state already
holds 100%. The host tracks the current position and velocity in a
**motion channel**. For a value that conforms to `ChannelValue`,
`$level.motionChannel` gives you access to that channel while the host
has a consumer for the binding.

| You want | Write |
| --- | --- |
| Show the destination immediately | `Text($level.convert { … })` |
| Read what the slider displays after each frame | `.samples(\.value) { … }` on the slider |
| Use the moving value to drive a second property in the same frame | [`.engine(sampling: $level)`](motion-and-channels.md#an-engine-that-samples) |
| Start, redirect or stop a movement | [`$level.motionChannel`](motion-and-channels.md#a-state-and-its-channel) |

Try the first two approaches in one view.

```swift
struct LevelExample: View {
    @State private var level = 0.2
    @State private var words = "20%"

    var body: some View {
        VStack {
            Slider($level)
                .samples(\.value) { shown in
                    let next = "\(Int((shown * 100).rounded()))%"
                    if words != next { words = next }
                }

            Text($words)
            Text($level.convert { "Going to \(Int(($0 * 100).rounded()))%" })

            Button("To the end") {
                try $level.motionChannel?.move(to: 1, .eased(.milliseconds(900)))
            }
        }
    }
}
```

The second caption says 100% as the button is pressed - `level` is where the
thumb is going. The first walks through what the thumb shows. `samples` takes
the key of the property it reads, always: `\.value` is the thumb's place, and
on the same slider `\.width` would be the width asked of it. The closure gets
the value in the key's own type, runs on the UI thread and builds nothing; it
writes `words` only where the words change, so three values that round to one
percent are one write.

The other form reads into a state, for a number something else uses too:

```swift
struct WidthExample: View {
    @State private var width = 120.0
    @State private var shownWidth = 120.0

    var body: some View {
        VStack {
            VStack { Text("Panel") }
                .width($width)
                .samples(\.width, into: $shownWidth, .every(.milliseconds(100)))

            Text($shownWidth.convert { "Asked width, as shown: \(Int($0))" })
            Button("Wider") {
                try $width.motionChannel?.move(to: 200, .eased(.milliseconds(600)))
            }
        }
    }
}
```

| A reading | What it does |
| --- | --- |
| begins | is handed what the view shows then, at rest too |
| with no cadence, `.always` | at most one delivery a frame, and only of a value that changed |
| `.every(.milliseconds(100))` | the first at once; later ones inside the window are replaced by the latest, which arrives as the window ends - the view itself moves on every frame |
| `into:` a state | the state holds the last value read, and lands there: a view showing that state does not travel to it |
| `into:` another state, or at another cadence | begins again: the state named now is handed what the view shows, and what waited for the one named before is let go |
| of a view that comes to show nothing of the property - a width left to the layout | delivers nothing, lets go of what waited, and a state read into keeps its last value |
| of a control the platform limits | reads what the control shows - a scroller sent past its end reads its end, a slider or a stepper written past its range its end - while the state keeps where it was sent |
| of a control no state carries - `Slider(0.4)`, a scroller with no `.scrollOffset($offset)` | reads where the user's hand left it |
| of a scroller coming to rest | is taken before `.onScrollStopped` is heard, so the handler of the rest finds the last offset read |
| of a view's frame, `\.layoutFrame` or `\.presentationFrame` | reads where its layout puts it, or the rectangle around what is drawn of it; `\.layoutFrame.width` is one number of it, delivered as that number changes ([frame readings](../interface/frame-readings.md)) |
| into the state that moves the property, one that state is worked out of, or a conversion's result | is said and reads nothing: it would feed itself, or need the conversion's way back |
| of a property the platform does not show on that view | is said and reads nothing |
| as its view leaves | ends |

### The keys a view is read by

A key belongs to the kind of view that shows its property, so the compiler
offers after `\.` exactly what the view can be read by:

| A view that is | Its keys |
| --- | --- |
| any visual element | `\.width`, `\.height`, `\.minimumWidth`, `\.minimumHeight`, `\.maximumWidth`, `\.maximumHeight`, `\.opacity`, `\.rotation`, `\.rotationX`, `\.rotationY`, `\.scale`, `\.scaleX`, `\.scaleY`, `\.translationX`, `\.translationY`, `\.pivotX`, `\.pivotY`, `\.background`, `\.layoutFrame`, `\.presentationFrame` |
| placed by a layout | `\.margin` |
| a range - `Slider`, `Stepper` | `\.value` |
| a scroller | `\.scrollOffset` |
| a `Layout` | `\.parameters`, in the layout's own parameters type |
| a shape | `\.stroke`, `\.lineWidth`; filled, `\.fill`; a `Rectangle`, `\.cornerRadius` |
| text | `\.fontSize`, `\.lineHeight`, `\.letterSpacing`, `\.textColor`, `\.tint`; a field, `\.placeholderColor` |
| a layout | `\.padding`; bordered, `\.stroke`, `\.lineWidth`; a stack, `\.spacing` and `\.lineSpacing`; a grid, `\.rowSpacing` and `\.columnSpacing`; a `Spacer`, `\.preferredWidth` and `\.preferredHeight` |

A stack's `\.lineSpacing` reads its current `spacing` while the stack
inherits that gap. An explicit line spacing supplies its own reading,
including zero.

`\.layoutFrame.width` and every other number of a rectangle is a key too, read
as that number. An application's own control names its own keys in an
extension of `SampleKeys` ([extending](../interface/extending.md)).

The target is ordinary state, so each changed reading rebuilds its readers. The
reading keeps its cadence across those rebuilds, writes only when the value
differs, and delivers the final value.

A reading is of what the view shows: it is delivered once the frame it reads
is shown, never ahead of it, and before whoever awaited the movement goes on -
so after `try await run.result()` the target already holds the last value. A
reading that waits for its cadence asks for no frames meanwhile: with nothing
else moving the display rests until the window ends, and one frame then
delivers what is there.

## Custom engines

Write a custom engine for frame arithmetic that needs memory or sequencing and
cannot be expressed as a conversion. An engine is attached to an element and
runs inside the host's display cycle, before the frame is shown:

| The engine | Runs | For |
| --- | --- | --- |
| `.engine(following: $x)` | after `$x` is written | a value worked out of another that needs memory |
| `.engine(tracking: $x)` | after `$x` is written, then each frame while it answers `.again` | time passing: a stopwatch |
| `.engine(sampling: $x)` | on each frame `$x` moves | a number that keeps up with a movement |
| `.engine(animating: $x)` | on each frame, and moves `$x` itself | a spring of your own ([an engine that animates](motion-and-channels.md#an-engine-that-animates)) |

```swift
struct Stopwatch: View {
    @State private var running = false
    @State private var elapsed = 0.0
    @State private var reading = "0 s"

    var body: some View {
        VStack {
            Text($reading)
                .engine(tracking: $running) { cycle in
                    guard running else { return .wait }
                    elapsed += cycle.elapsedSeconds
                    reading = "\(Int(elapsed)) s"
                    return .again
                }
            Toggle("Running", isOn: $running)
        }
    }
}
```

The engine contract is deliberately narrow:

- `following:` and `tracking:` name the states whose writes of a destination
  wake it, and `engine(sampling:)` the states whose frames of where the host
  shows them do; neither limits which values the closure may read;
- a time-driven engine may omit `tracking:`: its answer controls whether it
  receives another cycle;
- an engine following or tracking runs once after every render that
  describes its view; one sampling runs once its states have a sample, and
  then on each frame that changes one;
- a write made by the engine itself does not wake that same engine;
- `.again` requests the next display cycle, while `.wait` sleeps until a
  tracked state is written or a render rearms the declaration;
- `EngineCycle.elapsedSeconds` is the seconds since this engine last ran,
  capped at `EngineCycle.mostElapsedSeconds`, as a sample's velocity is per
  second; `nowSeconds`, `count` and `reducesMotion` describe the same display
  board;
- engines run by ascending `priority`, with stable registration order breaking
  ties;
- anything remembered between runs belongs in `@State` that the engine reads
  or writes;
- an engine does not await, ask the host for anything, or touch a control: it
  runs inside the frame the platform draws.

Like every attachment owned by an element, an engine is removed when that
element leaves the tree.

An engine that always returns `.again` keeps the display clock active. Return
`.wait` as soon as no visible work remains. An engine that animates a state
needs no reduced-motion branch: with less motion asked for, the value is put
at its destination for it. Any other engine that draws movement makes that
decision itself, from `cycle.reducesMotion`.

Use `.engine(animating:)` only when the engine owns the movement: while it is
mounted the state has that one animator, takes no motion, and a `move(to:)` of
it ends when the engine calls `finish()`. A second animator, or a
`.motionLaw(_:for:)` beside it, is a disagreement: none animates, the state's
writes land at once, and both places are said. Once its view leaves, the
state is the host's again. Ordinary motion laws remain the host's
responsibility and need no custom engine.

## Related contracts

- [Motion and channels](motion-and-channels.md) defines motion precedence,
  interruption, visibility, and layout motion.
- [Environment](environment.md) covers provided objects, standard host facts,
  sessions, dates, clocks, and time zones.
- [Platform contract](../platform-contract.md) records which native hosts have
  implemented and tested each public surface.
