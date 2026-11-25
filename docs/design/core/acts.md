# Acts

The tree says what the interface is. Some things are not a shape but something
that happens - navigate, show an alert, copy to the clipboard, put the keyboard
on a field - and Swift can no more perform those than it can create a label:
they are calls on the host's native objects. So the same split applies: Swift
describes the act and the host performs it.

```text
  handler: try await window.alert("Saved", message: "…")
     |
     v  Renderer.send -> ActCall(act, arguments, completion: -7) in the queue
     |                   (completion ids count down from -1)
     |  the handler suspends; the host is woken
     v
  host turn: HostBoundary.takeActCalls
     |  the host performs each act on its native objects
     v
  HostBoundary.reply(-7, with:)   or   HostBoundary.fail(-7, reason:)
     |
     v  Renderer.dispatch(-7): the continuation resumes on MainActor
  handler: the next line runs with the alert gone
```

## An act is a member

An act is a member of a contract - the library's are `ApplicationContract`'s and
its elements' - whose documentation says what the host does for it. A host
takes it as its name and the values it declares. An act of an element is aimed
through an
`@Aim`; an act of the application aims at nothing and is called with
`application.call` or `application.tell`. Arguments and answers are the values the
member declares, checked on the way back: an answer of another shape throws.

## The act queue

Acts wait in the renderer's queue until the host takes them, at the end of its
turn, after the render - so an act lands on the interface its handler just
changed. The queue and the completion registry are the UI thread's, as everything the
renderer keeps: a handler books its waiter there, and the host takes acts and
dispatches completions there, one after another. A task off the UI thread
sends an act by awaiting it, which runs it on `MainActor`.

## An act asks for a turn

An act is sent on the UI thread, and where no turn follows the code that sent
it - an application's own callback - nothing else would tell the host it
exists: it would sit in the queue until the next event, a pressed card never
coming back up. So `send` asks the host for a turn after queueing; a burst of
sends asks for one (concurrency.md#the-doorbell). A turn counts queued acts and
waiting saves as work.

## Completion ids

A continuation waiting for an act is registered under a negative id, counting
down from -1. Element handler ids are positive, so the two kinds stay apart on
a boundary that carries nothing but a number. The same counter serves an
animation's waiter (journeys.md), so a completion the host answers can never be
read as anything else. Completions belong to no element: they are one-shot,
outlive the render that created them, and are never swept when the tree is
rebuilt.

## Awaiting an answer

`Renderer.call` and every async API here belong to `MainActor`, as the
handlers awaiting them do: they run, and resume, on the UI thread, between the
host's turns, never beside a render the host is running. The reply
crosses as tagged values, so nothing is parsed: `focus` reads one bool, the
clock its numbers, and a failure throws `StateUIError.notPerformed` with the host's reason.

A resume is counted the moment the continuation is resumed and uncounted by the
handler as the first thing after its `await`. The job a resume produces does not
exist yet when the outcome is reported - it lands a moment later and posts a
turn - so a test waiting for a quiet queue reads this count to tell "the
resume has not landed yet" from "nothing to wait for". `dispatch` runs nothing
for a completion, for the same reason.

## A call ends with its run

A caller waiting for an answer waits in its run, and the run can end before
the answer comes: a later event under `.cancelPrevious`, the element leaving,
the task cancelled. The caller then stops waiting at once - it throws
`CancellationError`, which a superseded run ends with quietly - its id is let
go of, so an answer coming later reaches no one, and the host is told to stop
the call (`cancelCall`, the id as its argument, nobody waiting). The host
stops what it can: a request is cancelled through the platform's own call, a
question still waiting its turn leaves the queue. Every act ends the same
way; one that answers at once has nothing left to stop.

## A batch is not a transaction

The host takes the queue in order and starts each act in that order, but an act
that waits - a dialog waiting for the user, a scroll animating to a row - does
not hold up the one behind it, so answers come back in whatever order the host
finishes them. What puts one act after another is `await`: a handler that
awaits the first queues the second only once the answer is in.

## Every act is answered

A host takes typed calls and answers each by its id: `HostBoundary.reply` with
the values the act came to, or `HostBoundary.fail` with the reason it could not
perform it, which the awaiting `application.call` throws. There is no timeout: an
act may wait without bound - a dialog waits for the user - so a failure is
causal, told by the side that failed. An id answered twice resumes nobody
twice, `dispatch` answering false for a completion already gone.

## Saves ride as acts

The values kept states and scenes are waiting to save become acts when the queue
is taken: one per key, holding the last value, sorted by name. A key written five
times between two takes is one act (state.md). A handler that throws is reported
the same way, as an ordinary act the host logs.

## Aims

An act aimed at a control has to say which control, and a description rebuilt
every render has no object to point at. What survives a render is where the
element stands - the keys from the root down to it, each distinct among its
siblings - and an `Aim` is that place, declared where the view declares its
state:

```text
  @Aim(WebView.self) private var browser         declared, typed by the control
  WebView(address).aim(browser)                  put on a view
  try await browser.goBack()                     an act the control's type offers

  the differ, reaching the element, writes where it stands into the aim's box
  the act sends it as argument 0: the keys from the root down, each a number
  or the .id() name as text
  the host walks them from its root back to the control
```

What an author holds is declared one way for each kind: a value with `@State`,
which is written; a control with `@Aim`, which is called. Which member is which
follows what the native toolkits share: a value every host can hold and set is a
property, and something that happens is an act. Focusing, moving a map to a
region and stepping a web view back are acts - the platforms keep that state
read-only, or it means "again", which no value can say in a patch where an
absent field means unchanged. A scroller's offset is state both ways instead,
because this side has an engine to move it with.

`Node.aim` holds an untyped `AimBox`, because a node is not generic; the typed
`Aim<Target>` is what the author holds, and its type parameter is only surface:
it offers `goBack()` on a web view's aim and nowhere else. A fresh aim adopts
its predecessor's box by the path the walk found it at, as a fresh `@State`
adopts storage, so a handler captured three renders ago aims where one captured
now does. Every walk attaches the aim of every element standing in it: one
built again through its description, one carried or left as it stands through
what it keeps - the aim its parent wrote on it, its placeholder's, and the one
on its content's root (`RenderedNode.contentAim`). The key is stable, so the
writes are idempotent; and a conflict is two elements in one walk whichever of
them was built, ending as one of them leaves.

An aim takes no part in matching: a view carrying only an aim is identified by
its builder path or position, as if nothing were written on it. A named row
that an act can also reach is `.id("row-7").aim(row)`. The identity of a manual
key crosses as text, exactly as an element's own manual id does: a `.string`,
not a `.name` of the open vocabulary.

An aim put on two views in one walk is a conflict; the next act reports it and
the next walk's first attachment clears it. An act on an aim that reached no view
throws. An aim whose view left the tree keeps its last key, and the act reports
that no such view is on screen.

An aim identifies its control without owning it. A list's resolver borrows
the live item source weakly; the element's producer owns that source while
the list stands. Keeping an aim after the list leaves therefore keeps no
item content, including content that captures the aim itself.

## A movement sent to a property

`aim.move(\.width, to: 200)` sends one property of the aimed view to a value
and answers a `MotionRun` at once. The property is named by a key of
`PresentationKeys<Target>`, and a key answers a `MovingKey` made of a member
its contract declares `MovingProperty`: the compiler refuses a key the view's
contract has not got, a value of another type, and a member declared by its
description alone.

```text
  aim.move(key, to:, motion)             on the UI thread, in a run not superseded
      |  thrown: the aim stands on no view or on two, its view left
      |  refused before anything is written, the run ended .notStarted(.unsupportedProperty):
      |  the element does not wear the member, or the host does not realize it there
      |
      |-- a state drives the property --> StateMover: the state's own movement, below
      |-- the member does not travel, and no state drives it --> .notStarted(.noReceiver)
      v
  LocalTargets                            one object an element, while it stands
      a target a property: its value, the movement waiting for its message,
      the movement the host walks, those passed before it
      |
      |  the next message: the element's patch names the property with its target,
      |  a transition under the movement's law, the waiter's id (HostTransition.completion)
      v
  the host layer                          the property's described motion, from where it stands
      rested .animated      another change of the property .superseded      stopped .stopped
      nothing to walk .immediate(why)     the element released .detached
```

The target is the element's own and the core holds it: it stands over what the
description says of the property.

- **The same description again keeps it.** A body built again that says the
  same value changes nothing of the property: `RenderedNode.props` stays the
  description, so the differ finds nothing to send, and the movement goes on.
- **A description that says otherwise takes the property back.** Another
  value, none any more, or a state driving it lets the target go: the host is
  told the description, a movement still waiting for its message ends
  `.superseded` in the core, and one the host walks is answered as the
  description reaches the property. A write and a movement of one turn meet in
  the render that carries both, and the description wins there whichever came
  first: the render compares what it describes with what the last one told.
- **A complete message says the targets that stand**, laid over the
  description, and sends the movement the host walks with its target again. A
  host that walks it goes on; one made anew, or one that never heard of it,
  starts it - so the waiter is answered either way.
- **An element that leaves ends its movements `.detached`**, each once, in the
  render that lets it go, and nothing of it is carried. A view replaced under
  the same `.id` is another element: a movement accepted for the one before it
  belongs to that element's `LocalTargets`, never to the place.
- **Who answers.** A movement a message carried is the host's to answer; one
  no message carried yet, and every movement of an element that left, the
  core's. Nothing is answered twice: the core lets a waiter go as it answers
  it, and the host's word for it afterwards finds nobody.
- **The law.** A movement sent with no motion travels under what a described
  change of that property would: the element's own plan, kept on its rendered
  node, over the application's. `.none` at the call puts the property there at
  once.
- **A color of the theme** is the one in force as the movement is accepted.

`aim.stop(key)` stops the property where the host shows it. A movement still
waiting for its message ends `.stopped` in the core and its target goes back
to the one before it. One the host walks is stopped by the next message -
`HostRender.stops`, applied before the patch, so a movement sent after the
stop starts from where the property stood - answered `.stopped` with the value
it stood at, and that value is the target from then on. A property that rests
is left alone.

### A property a state drives

A property a state drives is the state's, and every view showing the state
moves with it: a movement sent to one of them through its aim is sent to the
state. The registration that drives the property carries a `StateMover` made
of the very binding the view was handed, and the rendered element keeps it by
property (`RenderedNode.movers`); a property with a mover never takes a
target of its own.

- **A state the host walks** - a number, a point, a color, a layout's
  parameters - is moved as its journey is: `move(to:)` under the binding's
  rule where the call names no motion, `move(to:_:)` under the one it names.
  The answer is the journey's own `MotionRun`, so a refusal of the state, a
  conversion's way back, an engine that animates it and rules that disagree
  all answer as they do for any movement of that state
  ([moving and waiting](journeys.md#moving-and-waiting)).
- **A state the host carries as it stands** - a material, a flag, a choice -
  is written, by the conversion's way back where it is a result, and the
  movement has ended as it is answered: `.reached(.immediate(why))`, the first
  reason that holds of `.alreadyAtDestination`, `.motionDisabled` and
  `.notInterpolated`. A stop of it stops nothing.
- **The value in the state's type.** A key's value is the state's own type
  nearly always; where it is not - a material sent to a background a state of
  a color drives - the value as it crosses is read back as the state's type,
  and one that cannot be is refused, `.notStarted(.unsupportedValue)`.
- **A key in the author's type.** `\.parameters` of a layout takes the
  layout's own parameters, where the member holds a number an axis: the key
  is made with what turns one into the other, and its target type names the
  parameters through `ParameterLayout`.
- **A member that moves only through a state.** `MovingProperty` says a
  movement may be sent; `travels: false` beside it says a described change
  does not animate, so there is no road of the view's own. A scroller's
  offset is such a member: with no state bound nothing receives the movement.
- **The host's realization is asked first**, as on the view's own road: a
  property the host does not realize on that element refuses the movement
  before the state is written, while a plain write of the state works
  whatever the host shows.

## An aim a view is handed

`@Aim` declares an aim; a plain stored property holding one - a child given its
parent's - borrows it. A borrowed aim is compared by the box it aims through and
never adopted, or a child handed another aim in the same place would take over
the one its parent holds. The walk tells the two apart by name: a wrapper's
backing property is the declared name with a leading underscore. An aim in a
model is the model's; the walk never enters a model.

## Focus and the keyboard

Focus is an act with two forms: `field.focus()` on a known view, and
`window.hideOnScreenKeyboard()` for whatever in a window has the keyboard. The first exists only
on the aim of an element that takes the focus itself - the `FocusElement`
tier, with `.isFocused` and the `.focused` visual state - so a text or a stack,
which never can, offers none. The focused control is
whichever one the user touched last, so the host asks its native focus system,
and StateUI does not mirror that identity as state. The second form lets a Done
button close a keyboard it did not open. On iOS a search field on the
navigation bar takes the whole bar while it has focus, the back button with it;
`hideOnScreenKeyboard()` is what gives the bar back, which is why the keyboard sample offers it.

## Where a view stands, asked

A view's aim answers how the view stands on the page now
(`Aim.presentationSample()`, the act `ViewContract.presentationSample`): a
`PresentationSample` - the rectangle its layout gives it, the one around
what is drawn of it, and its own move, scales, turn and opacity. It crosses
as fourteen numbers. Every host performs the act, and none decides
anything: the host layer answers it from the frame numbers a native half
reads off its toolkit on demand (`NativeElement.frameNumbers()`), by the
same arithmetic the two frame events are said with
(`MountedElement.presentationSample`,
[two rectangles](../host/runtime.md#two-rectangles)) - so a sample read
mid-movement is where the movement has got the view to, and what an event
would say at that moment.

A view that stands nowhere yet - in no window, or before a layout placed
it - fails as any aim on a view not shown does, and so does one the tree
dropped: a leaving view is asked nothing.

The trap is using the reading to follow a view. It is one moment, asked
across the boundary and answered a turn later; what must move with a view
reads its frame or follows the state that moves it.

## A window's acts

A question, a file dialog and the keyboard taken down belong to a window, so
they are its session's: `window.confirm(…)`, `window.openFile(…)`,
`window.hideOnScreenKeyboard()`, as `window.close()` is. What happens for the
whole application - an address launched, a word to the screen reader - is
the application's: `application.launch(…)`, `application.announce(…)`. One
road each, and on a desktop of several windows the question stands over the
window whose view asked it.

A window's act names the window by its first two arguments: its scene's key
and its own, as the tree keys both - names (`.name`), which the host layer
reads as names (`AskedWindow`); read as words they would name no window, and
every question would stand over the one the user is in. A session of no scene - the one a view
outside every window reads - names none, and its act asks in the window the
user is in; a session whose scene ended, or whose window closed, throws
`WindowError` before anything is sent - the scene's record standing or gone,
as a window's session holds its key and the session of no scene none, which
is what tells them apart once the record it holds weakly has left. The host finds the window by the two
keys once, in the host layer; a window that closed while the act waited its
turn is answered as the user dismissing it does.

## Dialogs

A dialog is not a shape, so it is an act: the handler suspends while the dialog
is up and resumes with the answer. Asking, waiting and branching is one
sequential thought; an act keeps it in one place where a binding would split it
into a state write here and a result closure there. No dialog names a page:
a handler holds a description of a page, not the page, so the host shows the
dialog on the page its window shows, the top sheet included,
which only the host can know.

## Files

The dialogs that open and save files are dialogs too, asked of a window and
awaited. Every platform's dialog answers a place - a path, a
document's address, a browser's file - and no place is portable: one has no
path at all. So a `ChosenFile` shows only its name; where it stands crosses
to the host and back unread, and the host reads and launches it while the
application runs. A save takes its contents before the dialog shows, as
some platforms hand a ready file over rather than ask for a place; the host
writes them where the user said, and the caller hears the file once they
stand written. Bytes cross as one run (`.bytes`), never a list of numbers.
A read says the most bytes it takes, or nothing for the whole file: each host
reads that much from the file's start and no further - a slice, a handle
read up to a count, a stream left after so many - so a file longer than the
application takes never reaches memory whole.

A `FileType` keeps its extensions bare, lowercase and once each, whatever
was written, so no host strips a dot or a star of its own. A dialog's title,
its button's caption and its starting folder are not asked for: not every
platform has them.

## Sharing

What the user shares - words, an address, or both - is offered from a window, as a
dialog is, and awaited: the platform's share sheet over it, the user choosing
where it goes. The answer is whether the user shared it, false where they
cancelled; a platform with no share sheet fails the act with that reason.
Three overloads take the words, the address or both, so nothing is ever
offered empty - the compiler refuses a share of nothing. The words and the
address cross apart, as a platform carrying both - a message and its address -
keeps them apart; one carrying a single text puts the address on a line after
the words.

## Launching

`application.launch` and `ChosenFile.launch` hand an address or a file to the
system, which opens it in the application it gives it. The answer is
whether one took it - false where nothing opens that scheme or kind - and
not that it opened: the application starts on its own.

## Requests

`application.send` asks a server through the platform's own networking - the
system's certificates, proxy and network rules hold, and the platform keeps
the cookies a server sets - and answers what the server said. Any status is
an answer: a 404 is the server's word, not a failure, and what throws is no
answer at all. The request crosses as its address, its method's name, its
headers as names and values in turn, sorted by name, and its body as bytes;
the answer comes back as its status, its headers the same way and its body.
The method token keeps the author's case in the public value, typed call and
host request; the named standard methods supply uppercase tokens.

Response headers are the provider's combined view. A provider can combine
or filter fields, and its session owns cookie handling; the browser filters
`Set-Cookie`. `HostResponse` lowers field names and joins repeated names in
the order the provider supplied, preserving existing values and their commas.
It sorts only the resulting unique names for the typed answer. The public
synthetic `HTTPResponse` initializer receives a dictionary, so it orders the
original names by UTF-8 before combining case variants. A dictionary carries
no field-line order to recover.

Common request validation is the host layer's too: `HostActPerformer` refuses
an address with no scheme except where the toolkit reads it against a page.

## Announcements

`application.announce` is an act for the same reason every act is one: it is
something that happens, at a moment, and no value on a tree can say "again".
It is for a change the user is not looking at - a finished search, a deleted
row - and nothing happens where no screen reader runs.

## Host events

An event the host raises by name has no element behind it - connectivity
changing, the battery reporting - so the application declares it in an
`ApplicationTier`, registers the raise with the host, and subscribes with
`HostEvents.on`. A raise reaches the subscriptions of its member, told apart
by its contract and its name together (`EventMember`), so two tiers may name an
event alike.
`HostBoundary.raise` is typed by the member, so a raise of another shape does
not compile, and the values arrive as the types the member declares. A raise
is one door in from any thread, as a post is (`RaisedEvents`): its values are
encoded where it is raised, and the raises wait, in order, for one job of the
UI thread's, which hands each to its subscriptions. Handlers run in
subscription order, each started on `MainActor` exactly as a control's handler
is, from the list as it stood when the raise was delivered: a handler that
cancels a subscription changes the next raise, not this one. Subscription ids
are never reused, so a cancelled subscription cannot take a newer listener
with it. A raise nobody subscribed to is an ordinary one.
