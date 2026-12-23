# Why StateUI is shaped this way

A few decisions shape every API StateUI offers. Each section below states one:
what StateUI does, why, and what was deliberately rejected. The rejected shapes
are not missing features waiting for a contribution. They were weighed and left
out on purpose, because each would cost one of the properties the section
names.

Read this page before contributing. A change follows these decisions; a
proposal to change one starts as a Proposal issue that answers the reason given
here ([Contributing](../../CONTRIBUTING.md)). The last section says what a
consistent API is and the rules every change to it keeps.

## Designed by a human, built with AI, for humans and AI

StateUI lets an author take an idea to a proven native application, and gets
it there faster. That author is a person, AI, or the two working together,
and StateUI is made that way itself. So every decision on this page is one
both can keep, and both are held to:

- **Each thing is said one way.** A concept has one spelling and one way in
  ([One road to one place](#one-road-to-one-place)): what an author learns
  once holds everywhere, and there is nothing to choose between.
- **A mistake shows where it is written.** Where a type can tell it, the
  compiler refuses it; where only running can, the library says so once
  ([A mistake is refused by its type, or said once](#a-mistake-is-refused-by-its-type-or-said-once)).
- **The same session gives the same patch**
  ([below](#the-same-session-gives-the-same-patch)): two runs can be
  compared, so a result is checked, not believed.
- **A test answers in the time a function takes.** An application's tests use
  its pages as its user does, with no platform's toolkit
  ([Testing an application](../interface/testing.md)), and one suite of tests
  holds every platform to the same contract
  ([Platform contract](../platform-contract.md)).

What makes an API exact enough for AI is what makes it quick to learn and
safe to change for a person. Whatever either writes is checked the same way.

**Deliberately rejected:** anything taken on trust, whoever wrote it - a rule
kept only by convention, a second way to say the same thing, a defect mended
with no test that fails without the mend.

## A property is one modifier: a value or a state

Every property of a control is one member of its element's contract, set by
one modifier named for the property. A property the host can carry takes the
value itself, or a state that carries it; one whose value no host carries - a
font family, an icon - takes its value, which a body that reads a state
changes:

```swift
struct Total: View {
    @State private var weight: FontWeight = .bold
    @State private var alignment: HorizontalAlignment = .center
    @State private var fade = 1.0

    var body: some View {
        VStack {
            Text("Total").font(.weight(.bold))
            Text("Total").font(weight: $weight)
            Text("Total").alignment(horizontal: $alignment)
            Text("Total").opacity($fade)
        }
    }
}
```

These are StateUI's two reactive paths ([Architecture](architecture.md)). A
value belongs to the description: when a state the body read changes it, the
body is built again, compared, and the host is sent the difference. A state
handed as `$weight` is carried by the host: a write reaches the native control
on the host's own cycle and no body is built again; a value that can move
travels to each new one ([Motion and channels](motion-and-channels.md)); and
what the platform reports lands on the same state. Every property that crosses
to the host as it is offers both paths, because each has the same shape; one
the library translates to the host's shape takes the state alone
([Two words](#two-words-state-and-binding)). The
value alone stays where no host can be handed it as it is - a brush's
gradient, a picture - where a change makes the native control anew, and for a
button's role, which hands the window's Return and Escape to the buttons it
shows and is said where the button is written.

Of two modifiers setting one property, the later wins, a value or a state
alike: `.width($width).width(100)` stands at 100, and a write of `width`
moves nothing; `.splitLength($a).splitLength($b)` follows `$b` alone. A value
written before a state stays beneath it - `.opacity(0.5).opacity($fade)` shows
the state's value, the stated one where the state has none. What a parent
writes on a view comes after the view's own body.

**Deliberately rejected:** a modifier without an argument that sets one value
of a property - `.bold()`, `.italic()`, `.center()`, `.leading()` and their
like.

- It has no state form. `.bold()` cannot be handed `$weight`; the only way to
  change it is an `if` in a body that reads a state, so the second path is gone
  for that property.
- An `if` around a modifier changes which element stands there. The `if` and
  `else` branches are distinct identities, and switching them replaces the
  element ([Builders and conditional identity](../interface/composition-and-identity.md#builders-and-conditional-identity)):
  the native control is made again, its focus, caret and selection go with
  it, and nothing moves from one look to the other.
- It cannot say no. Removing `.bold()` is the only way back, while
  `.font(.weight(.regular))` is one more value of the same member.
- It is a second spelling of one member. The contract, the hosts, the
  conformance cases and the [platform matrix](../platform-contract.md) all
  speak member by member; one member reached by several modifiers, each
  setting one of its values, has no one place where its support is proved.

## What an element cannot be without stands in its initializer

An element's initializer holds what the element cannot be without: its purpose
value - a switch's state, a slider's value, a field's words, a picker's
selection - given as a value or as a state, a button's action, and its words,
the face its user and a screen reader know it by. A control with a picture says
the two together, by the `Label` its `label:` closure returns; a menu's picture is
a modifier, `.icon(x)`, and so is the one a toggle shows while off,
`.offIcon(x)`. Everything
else - its look, which of its parts show (`.shows`), its options, what it
observes and where it stands - is a modifier. A `kind` is a control's form: a
switch, a check box or a button that stays pressed, a different native control
made anew.

```swift
struct Settings: View {
    @State private var wifi = true
    @State private var volume = 0.5

    var body: some View {
        VStack {
            Toggle("Wi-Fi", isOn: $wifi).kind(.switch)
            Slider($volume)
            Button(action: save) { Label("Save", icon: .download) }
            Label("Home", icon: .home)
        }
    }

    private func save() {}
}
```

**Deliberately rejected:**

- A purpose value written a second way. A modifier writing a switch's state
  beside its initializer would give one value two owners, and whichever wins,
  the other is read nowhere.
- A button without words. Assistive technology names every control; a picture
  standing alone is a button's words out of sight, `.shows(.iconOnly)`, which
  still name it.
- A face written as a closure of views. It is a second spelling of the same
  element, its arguments reversed, and it promises content a platform's button,
  menu or bar cannot hold.
- A `kind` saying which parts of a face show. A form is another native control;
  which parts show is look, which a style or a state may write.

## A model's properties are `@State`

StateUI has one state declaration, `@State`, and a class you own declares with
it the properties an interface uses
([State in a class](state-and-reactivity.md#state-in-a-class)):

```swift
final class Profile {
    @State var name = "Guest"
    @State var visits = 0
}

struct ProfileCard: View {
    @State private var profile = Profile()

    var body: some View {
        VStack {
            TextField(profile.$name)
            Text("\(profile.visits) visit(s)")
            Button("Visit") { profile.visits += 1 }
        }
    }
}
```

- **One declaration, its role decided by where it is used.** A model's
  `@State` is a view's `@State`: read in a body, a write builds that body
  again; handed to a control as `profile.$name`, it is carried by the host;
  named in an engine's `following:` or `tracking:`, a write wakes the engine;
  and the channel the host shows it on is part of it. A model needs no second kind of state, and an
  author learns one.
- **Precision.** The core records which state each body read while it was
  built, so `profile.visits += 1` builds again the bodies that read `visits`
  and none that read only `name`.

**Deliberately rejected:** Swift's Observation as what says which body is
built. A scope armed around a body's build merges every read made under it
into that body's, so each ancestor would be built for what its descendants
read; StateUI's own record of what each body read says it property by
property. A model another package owns is `@Observable` all the same, and is
used as it is: its properties are lent as a record's fields are, each heard by
a scope armed around the read of that one property alone
([Swift Observation](state-and-reactivity.md#swift-observation)).

## One kind of state, and its channel is part of it

A state is discrete: `fade` is where the value is going. Where it is now and
how fast it moves is the channel's, `$fade.motionChannel`, and the law it
travels under is the one declared for it, `.motionLaw(_:for: $fade)` - the same
state seen in motion ([Motion and channels](motion-and-channels.md)). A state named in an
engine's `following:` or `tracking:` wakes the engine when it is written by
anyone but that engine: a handler, the host, or another engine; reading a
state wakes nothing.

**Deliberately rejected:** a second declaration for a value that moves, a
declared type of its motion, and an engine woken by what it reads. Each would double
every API that takes a state, and where a state is used already says what it
is.

## Two words: `@State` and `@Binding`

One rule names how a view holds a value:

- `@State` owns the value and manages its state;
- `@Binding` borrows a state, with the host's reactive channel: the whole of
  it, or one part - a property, `$mix.volume`, or a position, `$levels[1]`.

Every member takes a value, which a body reads, or a `Binding`, which the
host carries - `Text(name)` reads, `Text($name)` is the channel
([Editing a record: three ways](state-and-reactivity.md#editing-a-record-three-ways)):

```swift
struct Mix {
    var volume = 0.5
    var balance = 0.0
}

struct Mixer: View {
    @State private var mix = Mix()
    @State private var master = 0.5

    var body: some View {
        VStack {
            Slider($mix.volume)     // one field of the record, carried by the host
            Slider($master)         // a state of its own, carried by the host
        }
        .engine(following: $master) { _ in }
    }
}
```

- **The road is the type's.** A `Binding` rides the host's channel, takes its
  commands and wakes an engine; a value is read where the body is built.
  Nothing decides it at run time.
- **One type for whatever is lent.** A field of a record is lent as the
  record is: the same `Binding`, the same controls, the same `@Binding` in a
  child, which does not know whether it edits a state or one field of one.
- **The owner stays the owner.** A field's binding writes through the record:
  the record is asked, kept and written whole, once, and a body that read
  another field is not built.
- **One language.** Two words say who holds the value: a child borrowing a
  state or a field of one says `@Binding`, a child given a value takes the
  value.
- **A translated value is a state, read by its element.** A value that
  crosses to the host as it is - text, on or off, a number, a day, a color -
  takes a value or a state. A value the library translates to the host's
  shape - a picker's place, a list's selected items, a tab, a stack's pages, a
  sheet - takes the state alone, and the element reads it as it is described:
  handing a state over never makes the body its reader.

**Deliberately rejected:** a type of its own for a part of a state, which
every member taking a state would have to take beside `Binding`, or refuse; a
binding made from closures, which promises nothing its type can keep; and a
second property wrapper for a field - two wrappers that look alike and behave
apart.

## Native controls, through what they expose

Each host renders with its platform's own controls, so an application looks
and behaves as that platform's own applications do: its keyboard, its
accessibility, its input methods and its theme come with the control. A control
is used through what it exposes publicly - its properties, events, styles and
the named theme resources its style reads. What every host must match is the
effect of the contract - the state written, the event heard once, the choice
shown - never the pixels.

**Deliberately rejected:** controls StateUI draws itself on every platform, and
reaching into a native control's template to make it look like another
platform's. The first would rebuild each platform's accessibility and input by
hand; the second breaks with the platform's next version. What a native control
cannot do stands in the [platform matrix](../platform-contract.md) as `–` with
its reason, or `☑️` with what is missing.

## One meaning, one element

What means the same is written once and stands wherever its context allows that
meaning: a `Button` is a page's button, a bar's item and a menu's entry - the
same value in each. The context decides only its look and the native form it
takes there, and leaves out by name what it cannot show.

```swift
struct Editor: View {
    var body: some View {
        let saving = Button("Save", action: save)
        VStack { saving }
            .toolbar { saving }
            .contextMenu { saving }
    }

    private func save() {}
}
```

**Deliberately rejected:** a type of its own for each place - a bar's button, a
menu's item. Two types for one meaning split its support, its tests and its
documentation, and a context refusing a meaning it allows refuses the author's
code for no reason the author can see.

## Every host is Swift, and decides little

Every host is Swift in the application's process and reads the renderer's
typed patch directly; Java on Android and C++/WinRT on Windows are only relays
beneath it. What two hosts would decide alike - layout arithmetic, gestures,
text rules, a list's cells, where a view stands - lives once in the host layer,
in Swift, with its own tests ([Host layer](../internals/host-layer.md)). A host
is a thin layer of its toolkit's calls.

**Deliberately rejected:** a serialized wire between the core and a host, a
host written in its platform's own language, and a rule kept in one host that
another decides too. One copy of a rule is one behavior on every platform, and
every host's suite proves it through the same conformance cases.

## Navigation and presentation are state

A navigation stack shows its path, an array of values; a modal page stands
while a `Bool` says so or an optional holds its item; the tab shown is a state
([Navigation and presentation](../interface/navigation-and-presentation.md)).
Going somewhere is writing a state, and the user's own way back writes it too.

**Deliberately rejected:** routers, navigation commands and command strings. A
state can be kept, restored, tested and read by any view; a command is gone the
moment it runs.

A question put to the user is the one exception, and it is one on purpose:
`window.alert`, `confirm`, `prompt` and `chooseAction` are awaited -
`let sure = try await window.confirm(…)` - because a question has an answer
and nothing else: no page stands behind it to keep or restore, the handler
that asks is the one that acts on the answer, and the platform's own alert
leaves no state worth holding between the asking and the answer. A sheet or a
popover the user works in is a page, and so is state
([Dialogs](../interface/interaction-and-actions.md#dialogs)).

## A control's method goes through a handle

An action on one control - focusing a field, scrolling a list to an item,
moving a map - goes through a `Control`, a handle kept in a state and pinned on the control the tree
rendered ([A handle on a control](../interface/interaction-and-actions.md#a-handle-on-a-control)).
A handle names the view it is pinned on and holds no control.

**Deliberately rejected:** references to native controls in application code.
A host makes, reuses and lets go of its controls; an application holding one
would keep a control the tree has dropped, and would be tied to one platform's
type.

## `some View`, never `any View`

The public API takes `some View`, and a builder keeps the type it was given.
The type stays known to the compiler and to the core: a view without a `body`
does not compile, and the core tells a navigation stack, a sidebar view or a tab
view from other views by its type.

**Deliberately rejected:** `any View` and type-erased wrappers as the public
API's parameters, which would turn those compile errors into failures at run
time - an array of `any View` placed as views among them, and a menu's
entries handed over as a list of `any`. Where a program chooses a view at run
time - one of several pages kept in an array - it erases the type itself,
explicitly, with `AnyView`; the library takes `some View` everywhere else. The
lists of `any` that stand are a contract's `members` and its `tiers`: metadata
of different types, never a view.

## A mistake is refused by its type, or said once

Where a type can tell a mistake, the compiler refuses it: an awaiting handler
with no gate, a write to a fact the host owns, a style key of another control.
Where only running can tell, the library carries on with what it can use and
says so once, naming what and where - a repeated identity, a whole number past
2^53, and in a debug build a write
built on a value another wrote while the handler waited. What no value can
mend stops the application instead: one persistent key's name given two
types, since the store holds one value under a name. An application routes
what the library says to its own log
([Complaints](../interface/composition-and-identity.md#complaints)).

**Deliberately rejected:** a mistake that compiles, passes its tests and does
nothing, with no word of it; and stopping a shipped application for one the
library can carry on past.

## A state belongs to the UI thread

A `@State`, its bindings and its channel are read and written on `MainActor`,
with no lock: a handler's lines between two `await`s run with nothing between
them, and a write is what the next read sees. Another thread posts -
`$x.post` - the one door in, landing on the UI thread in the order posted.

**Deliberately rejected:** state written from any thread under locks, where a
write costs a lock, two writers interleave inside one change and an author
reasons about threads in every handler.

## An awaiting handler passes through a gate

A handler with no `await` runs whole inside its event and names nothing. A
handler that awaits can still be running when its event comes again, so it
names a policy, which says what happens then: the event is let go, cancels the
run before it, waits, or runs beside it
([When the event comes again](../interface/concurrency.md#when-the-event-comes-again)):

```swift
@MainActor
final class Document {
    let saving = Gate(.ignoreWhileRunning)

    func save() async {}
    func autosave() { Task(gate: saving) { await self.save() } }
}

struct Toolbar: View {
    let document: Document
    @State private var query = ""
    @State private var found = ""

    var body: some View {
        HStack {
            Button("Save", policy: .through(document.saving)) { await document.save() }
                .isEnabled(!document.saving.isBusy)
            SearchField($query)
                .onTextChanged(policy: .cancelPrevious) { text in
                    try await Task.sleep(for: .milliseconds(250))
                    found = text
                }
        }
    }
}
```

- **The compiler asks the question, and only where there is one.** An
  awaiting handler without a policy does not compile - the compiler says it
  meets no synchronous handler, the cue to name a policy or a gate - and a
  handler with no `await` takes none. `onCreated` and `onDestroying` come
  once in an element's life, so nothing can come again behind them: they
  take an awaiting handler with no gate.
- **One gate for everything that touches one thing.** A policy given alone is
  the handler's own gate; a `Gate` is shared by every handler and task written
  with it - two buttons, an autosave - and its `isBusy` is a state a body
  reads. A handler says either the same way: `policy: .ignoreWhileRunning`,
  `policy: .through(saving)`, after the event's own arguments - only
  the gate has `isBusy`, and only it takes a task.
- **One spelling.** An event has one form for a handler that awaits, whatever
  its work shares.

**Deliberately rejected:** a default gate, which would hide the one question
an awaiting handler has to answer; a policy on each event
alone, which leaves a save and a delete of one document unable to hold each
other back; flags the author keeps, which take the compiler's question away;
one gate per policy shared by the whole application, where a save on one page
would hold back an unrelated button; and a second spelling for work started
from code.

## A run no longer wanted changes nothing

A run that a later event cancels, whose task is cancelled, or whose element
leaves the tree changes nothing from then on: its writes, movements, posts
and acts are refused - on every state, a model the page does not own
included - and each refusal is said once, naming what it refused. A slower,
older search never overwrites a newer one, and a page already left never
navigates. Work that must outlive its element goes to a task of its own,
which no run's end refuses
([Work that outlives its element](../interface/concurrency.md#work-that-outlives-its-element)).

**Deliberately rejected:** cancellation that only asks, where a run that never
checks for it writes on; and refusing only the page's own state, which would
let a page already left write through a shared model.

## The library takes one type of Foundation

The library's own ground is `StateUIFoundation`: the platform's C library behind
one import - `exp`, `sin` and the rest - and the days, times and zone names a
model keeps. An application may import it too, and a package of models may
depend on it alone. Of Apple's Foundation the library takes `Date`, for the
pickers of a moment, since that is the type everybody's models already hold.
What a zone's clock shows it asks the host. Handlers run on `MainActor`, drained
by the platform's own loop on Apple, and by the host through
`HostBoundary.runJobs` elsewhere.

**Deliberately rejected:** a `Date` of StateUI's own, which every model would be
converted into; Foundation for arithmetic, since one `import Foundation` for one
`sin` can multiply a Web module; and Foundation's timers, run loops and main
queue as the library's clock. The library runs on macOS, iOS, Android, Windows,
Linux and the Web, and nothing drains Foundation's timers and run loops on
Android or Windows ([Foundation boundary](environment.md#foundation-boundary)).

## The same session gives the same patch

Everything StateUI derives from a dictionary or a set is sorted before it
reaches a patch or an export, so one session rendered twice gives the same
patches. Two renders can be compared, a session can be replayed, and the
rendered documents change only where a verdict changed.

**Deliberately rejected:** any output in an order a hash or a memory address
decides.

## What the library offers is read by name

The library's own objects are read by name - `@Environment(\.application)`,
`\.scene`, `\.window`, `\.device`, `\.locale` - and an application's own object,
given with `.environment(model)`, by its type
([What the library offers](environment.md#what-the-library-offers)).

**Deliberately rejected:** a second spelling for the library's objects. Each
has one name, so a reader meets one spelling in every application; read by
its type, the object is still the one its name reads, and the library says
once which name that is - it carries on past what it can.

## Names say what a thing is

A modifier is the noun of what it sets, given a value or a state; a Boolean
reads as a statement (`isOn`, `showsBackButton`); an event is `on` followed by
what happened (`onClicked`, `onItemActivated`); words are whole (`minimum`,
not `min`). One concept has one word across the whole library.

**Deliberately rejected:** a verb or a value as a modifier (`.center()`),
abbreviations, and names that say what something resembles rather than what it
is.

## One road to one place

A consistent API is one where every place is reached one way, spelled one way,
and handed a type that says what it is: what an author learns once holds
everywhere, and a mistake shows where it is written. Every change to the
public API keeps to these rules:

- **One road.** A concept has one spelling and one way in: a property its
  member's modifier, several states read together `.multi`, a scroller's
  offset `.scrollOffset($offset)`, the application `NotesApp.register()`. A
  second road to the same place - an alias, a shortcut, an event repeating
  what the application itself wrote - is removed, not kept beside the first;
  a control's event telling what the user did stands beside the state that
  holds the value (`onToggled` beside `isOn`). A modifier taking a value in
  each of the forms its type is made of is one road: whatever takes a
  `Material` takes a `Color` and a `Brush` too, the same member written the
  same way.
- **Through the contract.** A property, an event and an act are written with
  the contract that declares them. What only a host needs - a key made from a
  name, the renderer, the lists of properties the hosts share - stands behind
  `@_spi(Host)`: an application meets what it writes, and the library exports
  no C function.
- **Typed values.** A value's type says what it is: a color is
  `Color(hex: 0x512BD4)`, and text read as one is `Color(parsing:)`, which may
  fail; insets name their edges `start` and `end`, which follow the reading
  direction; a button's role is a `ButtonRole`, a menu entry's and a bar
  item's an `ActionRole`. No string, number or flag
  stands for something that has a type of its own.
- **One shape for one kind.** A modifier gives back `Modified` - a composed
  view's configures the view and gives it back - and names a state it borrows
  `state`; a host's `run` ends the process where its toolkit
  holds the thread; every host's facade takes what the core takes, in the
  same words.
- **What an element starts, it ends.** A subscription, a ticker's run and a
  handler's writes end with the element or the run that made them:
  `.onHostEvent` ends with its view, and a run another replaced starts nothing.
- **A rule is a test.** Where a type can refuse a mistake, it does, and a
  closed road is proved by a listing that must not compile beside the open
  one; where only the sources can tell, a guard reads them. A rule nothing
  checks is not yet a rule.
- **Two surfaces, both named.** What an application writes and what an
  author adding an element, a value or the application's own acts writes are
  two surfaces, recorded apart and frozen alike; the second is the one the
  library's own controls are written with, so an application's control stands
  beside them as an equal, and its words - `setValue`, `onEvent`, a contract
  - appear on every view ([Extending StateUI](../interface/extending.md)).
- **What the platform does, and no more.** An act the library offers is what
  every platform does for an application and an application cannot do as
  well alone: `application.send` hands one HTTP request to the platform's own
  networking, which keeps its certificates, proxy, cookies and network
  rules, and answers the server's response. Retries, caching, encoding a
  model and a socket kept open are an application's own code over it, or a
  library of its own.

**Deliberately rejected:** an old spelling kept beside a new one, a
convenience overload that reaches a member a second way, and a public
declaration only a host uses. Each doubles what a reader learns and what every
host must prove, and an API with two roads to one place has no one place where
its behavior is decided.
