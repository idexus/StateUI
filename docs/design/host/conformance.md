# Conformance

How one suite proves that every host does the same work when it executes the
contract. A host looks as its platform's applications do - its tabs, menus
and controls are its toolkit's own - so what the suite asserts is never a
look: it is what executing the contract DOES.

```text
  core tests                 state, diffing, patches, contracts - pure Swift
  host layer tests           the arithmetic and the runtime every host shares - pure
  conformance                the contract's effects, on each real toolkit
  a host's own tests         its look, the native API behind a member, its traps
  the Gallery                real input from outside, walked on each platform
```

## What a case asserts

A case asserts effects of executing the contract: a state written, a handler
heard once or not at all, which choice, tab or page is selected or shown, a
value kept inside its range, words cut to their bound, what holds the focus,
what a press reaches, what is let go. Never a look the platform decides - a
native widget's pixels, its font, its kind, where the toolkit puts its own
parts: those belong to the host's own tests, beside the native API they
prove. What StateUI decides itself a case reads as an effect: the place its
layout gives a view, and the colors of what it draws, which hold no native
value to read ([a drawing read by its colors](#a-drawing-read-by-its-colors)). A
toolkit lays its views out on whole pixels - at 125% a pixel is four fifths
of a point - so a case compares a size or a place it reads within a point,
never exactly: a third of 280 points stands at 92.8 there. Half a point is too
close: Android takes each edge outward, so a view standing at half a pixel is a
pixel longer, which is half a point at two pixels a point.

## A case

A case is written once, in `lib/StateUI/StateUI.Conformance`, as a page,
what the user and the program do to it, and what must follow. It says which
members of the contract it proves and which it only needs - a button whose
click makes the change the case is about; it runs on a host only where the
host realizes all of them, by the host's register (`HostRegister`), so a case
can never pass on a host that does not claim the member, and its verdict is
on what it proves alone. A case proving a member the host's family does not
plan says so and does not run; one proving or needing a member the host lacks
names the gap. A case never asks which host it runs on.

A case proves its own family's contract alone - an element's family the
element and its own members, a tier's family its members on their wearers;
another contract's member it leans on, a text whose words show a button's
click, is what it needs. A verdict proved in another family's file would
outlive that family's revision: a fix there would leave the old ❌ standing in
the cell. `ContractCompletenessTests` holds the rule.

## One family per contract

Cases stand in families, one for each contract the library declares, as the
control dictionary has one page for each: `Contract/Controls/ButtonFamily.swift`
for an element wearing View, `Contract/Structure/` for the parts of an
application's structure, `Contract/Tiers/` for the tiers. A member's events
and acts stand in the family of the contract declaring them. `Families.all`
lists them, and a host's suite runs each family as one test - a large one in
parts - so a case added to a family runs on every host with no edit there.

Every cell of the dictionary has a case of its own contract's family: the
element itself - the host makes it - each of its own members, and each
tier's member on every element wearing the tier. `ContractCompletenessTests`
holds the families to that, so a host's run gives a verdict on every cell.

## A member's aspects

A member is covered by what it does, not by one sighting of it. A property's
floor is `MemberCases.holds`: the value the tree gives reaches the native
control, and so does the value the tree changes it to. An event is heard
once for the user's act and not at all for the program's; an act answers,
and refuses or cancels as the contract says. Where a property has an effect
a case can see without reading the control - a frame, a color StateUI draws,
what a press reaches - a case of the effect stands beside it. A property no
toolkit holds has its effect alone; where one host's toolkit holds a property another leaves to StateUI's
arithmetic - a stack's spacing - the second's driver says why it cannot read
it, and the effect proves it there.

## A tier's cases

A tier's member - a view's opacity, its being shown - is the contract's on
every element wearing the tier, and each element's ✅ is proven apart. A
tier's case is written once and made for each element: every element
wearing a tier has a specimen, the smallest of its kind standing where an
application puts one - a control in a stack, a span in a text's words, a
menu's item in a view's menu, a toolbar's on its page's bar, an arrangement
as the page - which the case dresses with the
members it writes, through the element's own `setValue`, and finds by its id
or as the one element of its kind; the page's tier stands each element
wearing it in a tabbed view's first tab (`Presented.page`). The case runs on
a host for each element the host realizes, and proves the member there.

Input cases send a press, pan or pointer movement to the specimen's own surface.

## A backend's element

A backend - a package realizing a library element on one host,
`lib/Backends/<Element>.<Host>`, for a library the platform does not ship -
is registered by the host's tests before the families run, as an
application's head registers it. From then on the element is realized
there: its family and the families of the tiers it wears make their cases
for it, and the verdicts stand in the host's column with the rest. What the
driver cannot know of the backend's own widget - a member it holds, an act
through it, what it reaches only past the toolkit - the host's tests hand the
driver beside it (`WinUIDriver.backends`, `GTKDriver.backends`).

## The driver

Each host supplies a driver (`HostDriver`, with the acts it does, in the host
layer, where an application's test window drives one too): how its toolkit
starts a page, turns, steps and draws a frame, what a user's act is through
its toolkit's own input path, and what a native control holds of a member,
as the contract writes the value. A driver reads through the element a case
found by its `.id()`, and names no widget to the case. What a driver cannot read or do
throws; where the driver says why it cannot, the case says so and does not
fail, and otherwise it fails - a nil never stands for "unknown". What its
platform holds nothing of - a value no control of it keeps, its effect proven
by another case - the driver lists apart (`platformHasNone`, or a read's
`because:`): a case needing it does not apply there. Besides a
member's value a driver reads a view's menu, a page's bar, whether a view
holds the keyboard, what a press at a point reaches, where a view stands in
its window, where it is drawn there - every transform on it and above it in,
a view leaving included, as its toolkit converts its bounds (`drawnRect`) -
the order a layout's children are drawn in as its native view
holds them, whether assistive technology meets a view as a heading, the
question and the file dialog the window shows, what the screen reader was
told, the theme the application shows in, what the host handed the system to
launch, the color StateUI draws at a point - never a native control's look -
the host's log, what it keeps, and how many views it holds alive; each read a
host does not have yet is its driver's "cannot". A case's first start of an
application is its first launch: the driver forgets what the host's stores
keep, and a start after it in the same case is the next launch, which finds
them.

Two reports a driver makes as the platform would rather than reads. The
platform's bars over a window's edges (`standUnderSystemBars`): a host whose
test window stands under none - Android's instrumented window - is told a
phone's status bar and gesture bar as its toolkit tells them, through the
host's own report of the window's insets; a host whose window has its own
(UIKit's) or whose platform stands nothing over a window's content leaves
it, so a case of the safe area proves on each host what a user meets there.
The keyboard docked at a window's foot (`standUnderKeyboard`), which no test
can raise at a height it knows: a host is told it as its platform tells
where the keyboard goes - Android among the window's insets, UIKit by its
own notice of the keyboard's frame, the Web by the visible part of the page
a phone's browser leaves - and a platform showing no keyboard on its screen
says so, which the case does not apply to.

A case's requests go to the HTTP server its driver names (`served()`, and
`held()` counting the requests it holds). A native host's driver names the
suite's own, on the machine's loopback, which the conformance package gives
every driver; the Web's names its page's own, which the browser's runner
answers. Node's parser takes no method it does not know, so the runner
answers a custom method from the request's own line, where the parser
gives it up. Both are requirements of the protocol, so a driver's own is the one
a case reaches: a method a driver adds outside the protocol is never called
through it.

A host with backends keeps its driver and its suite in a package of their own
inside the host's folder, `Testing` - the WinUI host's `StateUIWinUIDriver`,
the GTK host's `StateUIGTKDriver`, and their tests. They
register the host's backends, which depend on the host, so they stand beside
the host's package rather than in it, and everything there links the host's
one dynamic library. The driver reads the host's own views, so it is built
with the host in the debug build used by `stateui repo test`.

The Web host keeps its driver and its suite in `Testing` too, for another
reason: the suite is XCTest compiled to WebAssembly, which the package's own
JavaScript runs - in Node over a page with just enough of a DOM, and the
conformance suite in a browser, whose layout, focus, dialogs and input its
cases need - and what the driver reads, that JavaScript answers through
functions of its own (`CWebTesting`).

## The system's input

A few acts a driver sends only as the system sends a user's: WinUI raises a
text box's key-down and a keyboard accelerator from the keyboard alone, and a
test of a press's own path moves the mouse. The system delivers such input to
the window in front, or to the window standing at the point, whichever
application it belongs to. The driver brings the case's window in front first
- activated, and where the system keeps the front for another process, taken
through the input of the window in front - and sends nothing where its window
does not stand in front, or where another covers the point: the case fails
saying so, rather than reading a press nobody heard or typing into another
application. The refusal names what stood in front - nothing, or a window's
class and program - so a run refused by its machine's desktop says why: where
nothing stands in front, no window's input lends the front to the case's.

## A drawing read by its colors

What StateUI draws itself - a shape's outline, a canvas, a box's fill - holds
no native value a driver could read, so its cases read the colors it shows:
a dashed outline has gaps along a run of points where a solid one has none,
dashes shifted by their phase stand where the gaps stood, squared ends cover
more of a run of short dashes than flat ones, and a mitered corner reaches a
point just inside its outer side that a bevel leaves bare. A miter past its
limit is cut off however its platform cuts it - across the corner, or at the
reach the limit allows, as WinUI's XAML does - so its case reads a point
past that reach, on an outline sixteen wide: by more than a pixel at any
scale, as a screen at 125% stands four fifths of a point to a pixel. A
figure's points stand set in from its room, so a corner's outer side is
drawn inside it; a rectangle and an ellipse are set in by half their outline
on every host. A line and an ellipse have no corner: their joins are never
had there. A layout's box and a button's are read the same way - filled
inside, outlined at the edge, an oval leaving the corners bare - but a
button's own face may stand inside its outline, so there "nothing inside"
means nothing of the outline's color.

## A session

A case reaches its host only through its session: the page it starts, the
elements it finds, the acts it performs, the values it reads, and its
expectations. A session waits for an effect by stepping the host until it
holds, at most 150 steps, and sees that nothing happens by one turn of the
pump alone. A step taken while a resumed handler has yet to run
(`HostBoundary.resumesWaiting`) is work on its way, not waiting: it counts
apart, up to 1000, so a handler a busy machine runs late still lands, and
one that never runs is said, stranded. A wait that runs out fails the case: what a case waits for
comes, else the case proved nothing - a shape never drawn would pass "it
moved away from where it stood". Motion is driven by a test clock and display frames, never by
the time a machine takes. So is a gesture's speed: a case that pans,
pinches or turns two fingers starts on a still `DriverClock`, every step
heard at one time and its speed read over a frame, and the session fails
one started without it - a driver whose steps cross processes, as the Web's
do, would hand a busy machine's pace to the speed.

A mounted control can still be waiting for its window. Before input,
`waitForPlacement` asks for a nonempty frame on each turn. Only
`NotPlaced` means attachment is pending. Other errors, including a failed
layout pass, reach the case immediately. A wait that fails stops the
case before it sends input to the control.

A wait, a session's or a test's own, asks once a step and stops as it holds:
`for _ in 0..<n { guard waiting else { break }; step() }`. Under a `where`
clause the loop skips its step but goes on asking to its bound, and a
question that acts - a run of the main loop, a browser asked - then takes
the whole bound; `WaitTests` refuses the spelling.

What another process does is waited for by the clock: a web view's page
loads in its engine's own process, as fast as the machine lets it, and on a
loaded machine or a CI simulator one page takes seconds. The web view's
cases step the host until their effect holds or a bound of seconds passes
(`settle(for:until:)`, `WebViewFamily.pageSeconds`); a step count would make their verdict the machine's
speed.

## A color drawn

A color StateUI draws is read at a point of what it draws and held as a
screen shows it: where the smoothing of an edge touches the pixel read, a
color drawn whole comes back a few steps off in a channel - at one pixel a
point, the middle of a line four points wide is a pixel or two. `CaseHarness.shows`
and `expect(_:shows:)` take each channel within four steps of the color;
nothing drawn at the point shows no color. A color read is a `ShownColor`,
which answers `shows` and is never compared with a color whole: whole, an
edge's smoothing may keep it from ever matching, and a `settle` waiting on it
would run out and fail the case, its time the whole of the settle's steps.

Canvas checks require each sample inside the drawable extent reported
by the driver. The right and bottom edges lie outside. AppKit translates
both the drawing and its sample points by the negative origin of the same
native bounds. A shift or resize that removes a sample leaves the drawing
pending. AppKit and UIKit share the premultiplied RGBA reader in
`DrawingFrame`, which also checks that the bitmap has enough bytes.
Other controls can still be queried outside their bounds.

AppKit, UIKit, Android and GTK use `HostDriver.completedColors` for pending
drawings. A pending or short sample gets at most 150 host steps. A permanent
read failure throws `DriverCannot` immediately. In the Android and GTK ARGB
readers a missing array signals failure, an empty array waits for a frame,
and a full array can carry transparent pixels. GTK includes a transparent
background so even an empty canvas has a render node. The missing-file case
samples the center of an explicit frame. Its intrinsic size is checked
separately without that frame.

A run of points is read at once (`CaseHarness.colors`, `shows(_:on:at:)` with
points): a host that reads its window a frame at a time reads every point
from one frame, where one at a time would wait a frame for each - on Android
a tenth of a second a point, a dashed outline's run of thirty-seven points
three times over some twelve seconds in one message of the UI thread.

## The runner

The runner runs a family on a host and says one line for each case - passed,
failed, never here, not planned, the application's, a gap, does not apply, or
what the driver cannot do and why - and gives
the verdict on every member the cases cover. Each line is said as its case
ends, with its place in the run and how long it took ("[3/15] ... passed in
812 ms"), to standard error, which nothing buffers (`HostLog.note`): a long
run shows how far it has come, and a run that stops shows where. Nothing is passed over in
silence: a case proving no member fails, and a family none of whose cases
ran - an element the host realizes none of - says why for each, and its
verdicts say it too. Such a family fails where the register says nothing of
what stops it: a host that draws an element and never registered its members
would otherwise pass with nothing proved. A gap meant to stand is written in
the register with its reason. A failure names the host and the case, at the line of
the case's expectation. A host may run a large family in parts
(`Conformance.Part`), each every n-th case, the parts together every case
once, each writing its own file of verdicts; the dictionary reads them all.

## What a run proves

A run gives a verdict on every member its cases cover, one line each under
`lib/StateUI/exports/marks/<host>/<Family>.txt`, written with `STATEUI_UPDATE_EXPORTS=1`
and held to the file otherwise: ✅ where a passing case proved it, ✓ where it
proved it only through the host's own entry or read, ☑️ with what the host's
register says is missing - whichever way the case reached the member, since
the host's own road proves no more than the register admits -, – with why
where the host's family never has it or
a case proved it absent, 🧩 where the host leaves it to the application's own
registration, · with what the driver cannot do, or what the platform holds
nothing of, and why, ⏸ where its case waits on a member the host does not
realize, and "not realized", empty in the dictionary. A member of a failing
case gets ❌ with the case's first failure; one some cases proved while
another could not, ◐. Each file opens with the revision of its family it was
run at; a part written apart is `<Family>-<n>.txt`.
Those files are every mark a host's column shows: nothing a host implements
or declares by hand is marked until its own run says so. A test of a host's
look proves no member; it proves how the host draws.

## Nothing left behind

A view that outlives its element is no effect a case can see: the page shows
the same, and the host only grows. Every host's own suite runs one shared
walk instead (`LeavingWalk.outlived(on:)`): each element that is drawn stands on
a page alone, and each item of a page's bar on its bar, and a click takes it
away, shows it and takes it away again. Taken away the second time, the host
holds as many of its views alive as the first time - the count its tally
writes (`HostDriver.liveViews`) - and as many elements
(`MountedElement.liveCount`). The first time is the measure, not the page
before it: a toolkit may make a view of its own the first time a control is
drawn, and keep it. A count is a measure only of a page that changed: a click
after which the element did not come or go fails the walk, naming it
(`LeavingWalk.Unmoved`), as equal counts on an unchanged page prove nothing.
The toggle stands above the specimen. Removing a tall specimen leaves
the next click in place even if the host animates the layout between
the pointer press and release.

The elements' count finds what the views' cannot: an element a host still
holds after the tree dropped it, through an object that is no view - an
action a toolkit was handed, whose closure took the element, or the menu
entries it reads. A closure a host hands its toolkit takes what it calls,
never the value it was made in.

A toolkit may let go of a view a while after it leaves - MapKit on the Mac
keeps a map five seconds - so where more views are alive the second time,
the walk steps the host up to ten seconds for them to go: a view a toolkit
only keeps a while comes back to the count, one held for good never does.

Where a host also counts its live views by kind (`HostDriver.liveViewKinds`
- the Web host's debug build does, by class, tag and classes), an element
that leaves views behind names the kinds that grew: a view kept only now
and then is found by the one run that keeps it.

Each element walks twice: bare, then dressed - a look from every tier it
wears and an ear for every gesture; a bar's item an ear for its action and,
a button, a menu. A host answers a font, a color or a
gesture with a closure of its own, and a closure that holds its view keeps
it: a bare control never builds one. The walk marks nothing; an element a
toolkit itself never lets go stands outside it in that host's test, with its
reason.

## Every case of a closed vocabulary

A case proves a member by the values that show its effect - a button's main
action and its way out - so a case of a vocabulary no case writes never
reaches a host, and a host's table missing it stops the application only
where an application writes that case. Every host's own suite runs one
shared walk instead (`ClosedVocabularyWalk.untaken(on:)`): each member whose
value crosses as a number of a [closed vocabulary](../types/vocabularies.md)
is written, case after case and then none, to every element the host
realizes that wears it - one page an element, its specimen standing where a
tier's case stands it; an element whose kind makes another control stands
once a form (`Toggle(button)`), each form written the members the host
realizes on it, so a member one form leaves out by name is never written to
it. Each page first stands its specimen wearing none: what the host says of
the specimen itself - once a process, by whichever page says it first, so
where a host runs the walk in parts the page saying it moves - is no case's,
and only what it says after a case is written counts against it. The cases are what the member's own type reads back
from each number; a flag set reads every number, so it is written none,
each of its first eight bits alone, and those eight. Each case leaves the
host going on: the specimen in the tree, nothing new in the host's log - the
lines it wrote since its page started (`HostDriver.logged`), each page's
counted from its own start - and the words after it standing in the window
at the end. An element an author
writes only through a modifier of its own - a page's icon, a scroll
edge's look, a marker's role - stands on a page of its own, which writes the
members it knows; for any other it stands no specimen, and the walk says
so. A host whose UI thread may run a message only so long walks it in parts
(`untaken(on:part:)`), every n-th of the elements it realizes. The walk marks
nothing.
