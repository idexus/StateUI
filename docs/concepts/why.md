# Why StateUI is shaped this way

StateUI lets you write an application once, in Swift, and gives it to each
platform as that platform's own: its controls, its keyboard, its accessibility.
A few decisions make that work, and they decide how every line you write looks.
This page says what they are, what each gives you, what it costs, and why it was
taken.

| What holds everywhere | What it gives you |
| --- | --- |
| [The screen follows the state](#the-screen-follows-the-state) | nothing on screen to keep in step by hand |
| [Every control is the platform's own](#every-control-is-the-platforms-own) | an application at home on each platform |
| [A state is read, or handed over](#a-state-is-read-or-handed-over) | speed you choose where it matters |
| [A value is where it is going](#a-value-is-where-it-is-going) | movement without code that moves things |
| [One thing is said one way](#one-thing-is-said-one-way) | what you learn once holds in every place |
| [A mistake shows where it is made](#a-mistake-shows-where-it-is-made) | the compiler, or one clear sentence, instead of silence |
| [Work that awaits says what happens next](#work-that-awaits-says-what-happens-next) | no double saves, no answer that comes too late |
| [What you write can be checked](#what-you-write-can-be-checked) | tests in milliseconds, and proof for each platform |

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

The user moves the same values: their way back shortens `path`, and a swipe that
closes the sheet writes `false`. So the state is always what the user sees, and it
can be kept until the next launch, set by a test, or read by any other view. A
command to go somewhere is gone the moment it runs, which is why there is no
router.

**There is one kind of state.** `@State` owns a value, in a view or in a class of
yours; `@Binding` borrows it, whole or one field of it. How a state is used says
what it does, so there is nothing to declare twice and no second kind to learn:

```swift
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

Only what read `days` is built again when it changes. A model from another
package that is `@Observable` works as it is.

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

Most properties take a value or a state, in one modifier, and the difference is
the most useful thing to know about speed:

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
            Text(volume == 0 ? "Muted" : "Playing")
        }
    }
}
```

| You write | What happens when it changes |
| --- | --- |
| `Text(name)` - you read it | the body that read it is built again, compared, and the difference reaches the screen |
| `Text($name)` - you hand it over | the platform's control is given the new value; no body is built |

Reading is right for anything that changes what is on the page: an `if`, a
list, words worked out from several states. Handing over is right for what
follows a finger or a clock. Both may be used for one state, as above.

*It costs* noticing the `$`. A few values cannot be handed over because the
library has to work something out first, such as a gradient or an icon, and
they take the value alone; a selection takes the state alone. The compiler tells
you which.

## A value is where it is going

A state holds the destination, never a value on its way. Writing `open = true` is
true at once, for every line of yours, while the screen travels there under a law
you declare beside it:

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

So your logic never meets a number halfway, a test does not wait for an animation,
and a user who asks for less motion gets the same application without it. Where the
value is now, how fast it moves and when it arrives belong to the state's
channel, `$width.motionChannel`, for the few places that need to know.

*It costs* one idea to learn. More:
[Motion and channels](motion-and-channels.md).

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

- **The same session gives the same result.** Nothing the library sends to the
  screen depends on a hash or an address, so two runs can be compared.
- **A test uses the application as its user does,** pressing a button by its words
  and reading what shows, with no simulator and no window:
  [Testing](../interface/testing.md).
- **A platform's support is measured, not promised.** One suite of cases runs on
  every platform, and what each case found - that a thing works, works in part or is
  missing - is the mark you read in the [platform contract](../platform-contract.md).

This is also what lets a person and an AI build together: whatever either of them
writes is checked in the same way, and nothing has to be taken on trust. StateUI
itself is made so.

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

Say what the page is for each value of its states, and hand a state over where
something follows it. Let the compiler and the log correct you, write the test for
the one slip you fear, and look at the page on each platform you ship. The rest of
the handbook is the detail of these five sentences:
[State and reactivity](state-and-reactivity.md) is the one to read next.
