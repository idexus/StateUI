# Why StateUI is shaped this way

Why can a read-only label take the same binding as a text field?
Why can a value be 100% while the bar showing it is still halfway there?
Why do you have to say what a second press of **Save** does while the
first save is still running?
These choices make the behavior of a page visible in the Swift code you
share across platforms. Each has a trade-off.

| What holds everywhere | What it gives you |
| --- | --- |
| [The screen follows the state](#the-screen-follows-the-state) | nothing on screen to keep in step by hand |
| [Every control is the platform's own](#every-control-is-the-platforms-own) | an application at home on each platform |
| [A state is read, or handed over](#a-state-is-read-or-handed-over) | choose which view code runs again as a value changes |
| [A value is where it is going](#a-value-is-where-it-is-going) | use the destination immediately and follow the motion separately |
| [One thing is said one way](#one-thing-is-said-one-way) | what you learn once holds in every place |
| [A mistake shows where it is made](#a-mistake-shows-where-it-is-made) | the compiler, or one clear sentence, instead of silence |
| [Work that awaits says what happens next](#work-that-awaits-says-what-happens-next) | control over repeated actions and late replies |
| [What you write can be checked](#what-you-write-can-be-checked) | fast tests for your code and a record of what works on each platform |
| [A person and an AI build together](#a-person-and-an-ai-build-together) | either of you can take over without the original conversation |

## The screen follows the state

You describe what the screen is for a state, and change the state. Which page
shows, which sheet is open, what is selected, which theme holds: each is a value
you write and read like any other.

```swift
struct Notes: View {
    @State private var path: [Int] = []
    @State private var adding = false
    @State private var query = ""

    var body: some View {
        NavigationStack($path) {
            VStack {
                Button("Open note 7") { path.append(7) }
                Button("New note") { adding = true }
            }
            .sheet(isPresented: $adding) {
                Button("Done") { adding = false }
            }
            .toolbar { SearchField($query) }
        } destination: { number in
            Text("Note \(number)")
        }
    }
}
```

The user changes the same values. Going back shortens `path`, and a swipe
that closes the sheet sets `adding` to `false`. You can save the navigation
path for the next launch, set it in a test or read it from another view.

**There is one kind of state.** `@State` owns a value, in a view or in a class of
yours; `@Binding` borrows it, whole or one field of it. How a state is used says
what it does, so there is nothing to declare twice and no second kind to learn:

```swift
@MainActor
final class Trip {
    @State var title = "Kraków"
    @State var days = 3.0
}

struct TripEditor: View {
    @State private var trip = Trip()

    var body: some View {
        VStack {
            TextField(trip.$title)
            Stepper(trip.$days)
            Text("\(trip.title), \(Int(trip.days)) days")
        }
    }
}
```

Only what read `days` is built again when it changes. You can also use an
existing `@Observable` model by [reading its properties through a binding](state-and-reactivity.md#swift-observation).

One thing is not state: a question. `try await window.confirm("Delete it?")`
waits for its answer in the handler that needs it, since nothing of it is left to
show or to keep.

*It costs* writing a state where you might have called a method. More:
[State and reactivity](state-and-reactivity.md),
[Navigation and presentation](../interface/navigation-and-presentation.md).

## Every control is the platform's own

A `Button` is an `NSButton` on a Mac and a `UIButton` on an iPhone. Focus, screen
readers, input methods, the dark theme and the next system's look come with it,
and nobody has to build them again. StateUI promises the same effect on every
platform: the state written, the event heard once. It does not promise the same
pixels.

A control is used through what the platform lets an application use, and never by
reaching inside it, because that breaks with the platform's next version. What a
platform cannot do is written down with its reason, member by member, on each
[control's page](../controls/README.md), and a view can ask while it runs:

```swift
struct SizeField: View {
    @Environment(\.device) private var device
    @State private var size = "M"
    @State private var showing = false

    var body: some View {
        HStack {
            Picker(["S", "M", "L"], selection: $size).isOpen($showing)
            if device.honors(PopupElementContract.isOpen, on: PickerContract.self) {
                Button("Choose") { showing = true }
            }
        }
    }
}
```

Your application and StateUI are Swift in one process, and the platform's own
controls are called from there: no second runtime, and nothing turned into text on
the way.

*It costs* one look for all platforms: styles dress a control as far as the
platform allows, and an identical figure is a shape or a
[Canvas](../controls/Canvas.md).

## A state is read, or handed over

A volume slider can change many times during a single drag. The label
below has two possible captions. How often should the stack be built?

```swift
struct Player: View {
    @State private var volume = 0.4

    var body: some View {
        VStack {
            Slider($volume)
            Rectangle()
                .fill(.steelBlue)
                .height(8)
                .scaleX($volume)
            Text(volume == 0 ? "Muted" : "Sound on")
        }
    }
}
```

The slider writes through `$volume` and the rectangle follows the same
binding. The caption reads `volume` while the stack is built. That one
read makes StateUI run the closure again as you drag, even when the words
stay *Sound on*.

Try `Text($volume.convert { $0 == 0 ? "Muted" : "Sound on" })` instead.
The conversion runs when the volume changes. The stack's content
stays in place. The caption gets a read-only binding because the
conversion only goes one way.

Both layers of reactivity are useful. If muting should remove the
rectangle from the layout, an `if` that reads `volume` is exactly what
you want. If only a property changes, a binding can save you the work of
describing the surrounding views again.

*It costs* knowing where you read a value. Even a small read in a large
closure can make the whole closure run again. [See how to keep a read
local](state-and-reactivity.md#selecting-a-reactive-path).

## A value is where it is going

A control can show the result of a decision while other parts of the
screen are still moving. In PackLight, for example, the number tells
you immediately that your pack is over the limit while the gauge fills.
The same principle applies to a panel changing width.

```swift
struct Panel: View {
    @State private var width = 80.0

    var body: some View {
        VStack {
            Rectangle().fill(.teal).height(40).width($width)
            Button("Wider") { width = 240 }
        }
        .motionLaw(.spring(response: .milliseconds(350)), for: $width)
    }
}
```

Press **Wider** and `width` is already 240. The motion channel tracks the
width on screen and its velocity. Another view bound to `$width` can join
the movement halfway through and follow the same spring. With motion
disabled, the application makes the same decision and the panel reaches
240 immediately.

*It costs* choosing which value you need. Use `width` for the destination.
To position a marker at the moving edge, [sample the channel on each
frame](motion-and-channels.md#an-engine-that-samples).

## One thing is said one way

What you learn in one place holds in the next, and neither you nor an AI writing
with you has to choose between two spellings of the same thing.

- **A property is one modifier with a value.** `.font(.weight(.bold))`, never
  `.bold()`. A word without a value could not take a state, could not be turned
  off except by an `if`, and an `if` around a modifier makes the control anew,
  its focus and its selection lost.
- **What a control cannot be without is in its initializer:** its words, its value,
  its action. Everything else is a modifier.
- **One meaning is one element.** The button you write on a page is the same
  value in a menu and on a bar; the place decides its look.

```swift
struct Draft: View {
    @State private var text = ""
    @State private var saved = ""

    var body: some View {
        let save = Button("Save") { saved = text }
            .isEnabled(text != saved)
        TextEditor($text)
            .toolbar { save }
            .contextMenu { save }
    }
}
```

*It costs* a few characters more in some lines.

## A mistake shows where it is made

The worst mistake is one that compiles, passes its tests and does nothing. Where a
type can tell it, the code does not compile: a style of another control, a write to
a value only the platform reports, an awaiting handler that does not say what a
second press does. Public API takes `some View`, so the compiler always knows what
is where.

What only running can tell, the library says once in the log, naming what and
where, and goes on with what it can use: a list with no room to stand in, a repeated
identity, a modifier a bar cannot show. A shipped application is not stopped by a
mistake it can live with.

*It costs* reading the log while you build. An application can send those lines to
its own: [Complaints](../interface/composition-and-identity.md#complaints).

## Work that awaits says what happens next

A handler that awaits can still be running when its button is pressed again. No
default is right for a save, a search and a counter alike, so the handler says it,
and without that it does not compile:

```swift
struct Search: View {
    @State private var query = ""
    @State private var found = ""

    var body: some View {
        VStack {
            SearchField($query)
                .onTextChanged(policy: .cancelPrevious) { words in
                    try await Task.sleep(for: .milliseconds(250))
                    found = "Results for \(words)"
                }
            Text(found)
        }
    }
}
```

A run that a newer one replaced under `.cancelPrevious`, or whose view has left the
page, is over: StateUI refuses what it still writes to a state or asks of the
platform, and cancels the request it waits for. So a slow old answer never covers a
new one.

Two things stay yours. A page under a sheet or another page has not left, and
another button is another run: where an answer may no longer belong - after a reset,
for another document - [compare what you started
with](../authoring/retry-page.md). And nothing takes back what a server has
already done.

State lives on the UI thread, with no locks: between two `await`s nothing
else touches it, and what you wrote is what you read next. Another thread hands
its value over with `$x.post(…)`.

*It costs* naming a policy in every awaiting handler. More:
[Concurrency](../interface/concurrency.md).

## What you write can be checked

- **Your page.** A [test](../interface/testing.md) can type in a field, press
  a button and read the result without opening a native window. Given the same
  state and inputs, StateUI sends the same updates to the screen.
- **The platform.** The [platform contract](../platform-contract.md) shows
  which controls, properties and events pass the same checks on each platform
  and where support is partial or missing.

*It costs* a separate check on the device for things a test window
[cannot show](../interface/testing.md#what-a-test-window-cannot-show),
such as how a screen reader announces a button.

## A person and an AI build together

You can write a page and ask a coding agent to test it. You can also open a
page the agent wrote and change it by hand. No part of the API is there for
the AI alone. StateUI itself is built this way.

**You decide what the test should check.** The first version of
[Notes](../authoring/first-day.md#what-does-newest-mean) passes all eight
tests. The agent understands “newest first” to mean the most recently
created note. You mean the most recently edited one. A single question
reveals the difference.

> If you add a line to an older note, should it move to the top?

Your answer becomes a [test](../../apps/Notes/Tests/NoteOrderTests.swift).
Opening the note leaves it in place. Editing it moves it to the top.

**The next author can find the rule.** In the
[editor](../../apps/Notes/Sources/NotePage.swift), `TextEditor(note.$text)`
tells you where the words go. Its `.onTextChanged` handler leads straight to
[`noteChanged`](../../apps/Notes/Sources/Notebook.swift), which moves the
note and saves it. You or another agent can change that rule and run the
test without seeing the original conversation.

If the compiler rejects a name, you and the agent can use the same
diagnostic to [look it up offline](../authoring/README.md#look-up-a-symbol-offline).
For example, run this in `apps/Notes` to see the signatures of the event
handler in the version Notes uses, along with an example and a test.

```sh
stateui explain TextEditor.onTextChanged --full
```

*It costs* a little time to turn a phrase like “newest first” into an
example you can both check. [From a request to a passing test](../authoring/README.md)
shows one way to do that.

## What you will not find

Each of these was weighed and left out on purpose.

| You may look for | Why it is not there | Write |
| --- | --- | --- |
| `.bold()`, `.center()` | a second spelling, with no way to take a state | `.font(.weight(.bold))`, `.alignment(horizontal: .center)` |
| a router, `push`, `present` | a command leaves nothing to keep, restore or test | `path.append(…)`, `showing = true` |
| a binding made from two closures | nothing could carry it to the platform or say when it changed | `$x.convert { … } back: { … }`, or `$record.field` |
| a second kind of state for a model or for an animation | where a state is used already says what it is | `@State`, everywhere |
| the native control behind a view | it is made, reused and let go by the platform, and ties you to one | a [handle](../interface/handles.md), or [a control of your own](../interface/extending.md) |
| the same drawing on every platform | each platform's input and accessibility would be built again by hand | a [style](../interface/styles-and-drawing.md), a shape, a canvas |
| `any View` | errors the compiler finds would wait for the user | `some View`, and `AnyView` where a program really chooses |
| a ready workspace, a docking window | it is an application's own view, built of smaller blocks | [Studio](../../apps/Studio) shows how |
| timers and run loops | nothing turns them on every platform | `Task.sleep`, `Ticker` |

## What it means for you

Start with what the user should see and do. Describe the page for each
state, and pass a state's binding to whatever follows it: a control, a
movement. Let the compiler and the log correct you, then write a test for the
mistake you most want to catch. Try the page on each platform you ship.

Next, [State and reactivity](state-and-reactivity.md) shows when to read
a value like `name` and when to pass its binding, `$name`.
