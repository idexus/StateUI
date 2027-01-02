# The Web runtime

The Web host is the runtime every host shares ([the runtime](../../host/runtime.md))
in a browser's page: the application, StateUI and the host are one WebAssembly
module, Swift compiled with the Swift SDK for WebAssembly, and a small
JavaScript relay beneath it calls the DOM. The host layer supplies the mounted
tree, the patch intake, the pump, the animator, the state channels and the
display cycle; the Web half supplies what only the page can - the display
frames, the DOM elements, the browser's layout, and the window.

## The Web runtime

`WebRuntime` holds the host layer's runtime (`HostRuntime`), which holds the
elements every runtime holds alike: the core link, the intake, the mounted
tree whose native halves are `WebElement`s, the pump, the animator and what
follows it, and the display cycle on the page's frame clock. It is the
runtime's `RuntimeToolkit` - after a render that touched the chrome it shows
the window, and after every render and a frame's walk it says the page may
have moved. An act the host does not perform yet
fails at once, so a handler awaiting it goes on.

## Starting

The page loads the module - and beside it the application's `stateui.json`,
which the tool lays by the page's `index.html` - and calls its `_start`, which
runs the head's `main`: it names the application and calls `WebHost.run()`,
which reads what the application is off that file (its name, identifier,
version and build; none where the page stands without it). The host
claims the page's one thread as the UI thread, hands the relay the two
functions the page calls it through, and starts in the order every host keeps
([starting](../../host/runtime.md#starting)): it tells the core what it
realizes and what the page stands on, hands it the values kept in the
browser's storage, brings back the scenes kept when the page was left
(`SceneKeeper`) - else connects the window launch opens - and runs the first
turn; then `main` returns. The module lives on with the page; from then on
the browser calls it, as the user acts and as the display draws.

While the module loads, the page shows the application's name in its
middle, what its head says there ([the page](../../tooling/web-heads.md#the-page)),
a ring turning and a bar of how much of the module has come, read
as its bytes arrive against the length the server says. A server sending it
compressed says the compressed length, so the bar then shows no share until
the module is in. Full, it stays full while the browser compiles the module -
a bar that went back would read as loading undone. The first turn done, the
page fades it away.

## The relay

JavaScript/stateui-web.js loads the module and hands it two sets of functions:
the relay's, which the C header `CStateUIWeb.h` declares as the module's
imports, and the system interface, WASI, which a Swift program asks of its
machine. The relay keeps every DOM element Swift makes under a number - one
let go of is no element's again, so what still names it, an act that waited,
reaches nothing rather than an element made after it - and
words cross as UTF-8 and their length in bytes. Words and bytes are read
from the module's memory while the call lasts: once it returns, the memory
they stood in is the program's again - a short string's own, on the stack -
so what the relay keeps for later, the words a live region says after a
pause or a file's contents, it reads or copies at once. It decides nothing of
StateUI's: it makes, places and changes elements as Swift says, calls Swift
back when one hears an event, and keeps the keyboard's way through a strip of
tabs and a menu, and a field's focus under a pressed button, as the page's
own.

The page calls Swift through function pointers. The host hands the relay two
`@convention(c)` closures - one for a listener's number, one for a display
frame - and each arrives as its index in the module's function table, which
the page calls; the module exports no function of its own beside `_start`.
The table is exported only when the head links with `--export-table`, which
`StateUIHead` passes for a Web head.

Every call from the page ends with a turn: a listener's handler, or a display
frame, may leave jobs a resumed handler queued, a render a write asks for, or
acts. Then the host asks the core when the page is to call again
(`nextWake`) and hands the relay one timer for it, `wake_after`, which
replaces the one asked for before: at once where work is left, or when a
sleep comes due. One thread runs everything, and the browser's event loop is
its loop ([WebAssembly](../../core/concurrency.md#webassembly)).

The wake test delays the first long timer across frames. Once the timer
is armed, the test lets the page run until the callback fires, with a
deadline. A synthetic host step would enter Swift again and replace the
pending timer. Each request before and after the callback must use the
browser's maximum delay while the sleeper still has that much time left.

The browser raises some events from inside a call: a frame's document loads
as its element is put in the page, in the middle of the turn that lays the
page out - and that turn runs in the body of the call that asked for it, a
press's handler, before the call ends. So the relay counts the calls that
stand open (`WebRelay.entry`): one made inside another is a part of the
outer one, and what runs after a call - the turn, the layouts placed, the
views saying where they stand - runs once, as the outermost ends. The trap
is ending the inner call as any other: a view put in the page, and not yet
given its size, would say a frame its layout never gave it.

Words read back - a field's value - are read in two steps: the relay encodes
them and answers their length, and Swift hands it a buffer of that length to
copy them into.

### What already stands

The relay writes only what changes: an element's words or an attribute that
already says what Swift asks is left alone, and new words for an element
holding one text node change that node's `data` in place. A view shown again
as its look follows the pointer - a bar's button pressed, hovered - writes
its words and attributes again, and a text node replaced between a press and
its release is a click WebKit never sends (Chrome sends it, so the suite's
browser alone never shows it). `WebRelayWritesTests` holds both: the same
write changes nothing, and a press on a bar's button replaces no node.

A DOM event crosses by its name, and a name is only ever the DOM's - an
application's custom element hears its own `closed` or `focus`. What the
relay reads for the host out of one event or more - Return that commits no
input method's words, the keyboard coming into an element or leaving it, a
popover taken down, a key for a shortcut - crosses as a number of a Swift
enum (`WebListenerKind`), as every closed vocabulary the two share does: a
canvas's operations, a pointer's kind, a frame's step, a theme. The
relay holds each as an object whose names and numbers mirror its enum's
cases, marked `// Swift: <Enum>`, and switches over those names, never over a
bare number; `RelayVocabularyTests` holds both. What only Swift knows, it
tells: the names of the keys writing no character, which the relay numbers
by, it hands over as it starts (`name_keys`).

The relay answers WASI for a page that has no files: standard output and
error go to the console a line at a time, the clocks are the page's, random
bytes are the browser's, and the environment is the page address's `STATEUI_`
parameters - `?STATEUI_TALLY=1` - so the diagnostics a host reads from its
environment are read here as everywhere.

## The stack

A Web head links with an 8 MB stack, the main thread's on macOS and Linux,
placed first in memory with the data after it. WebAssembly's stack lies in
the module's linear memory, and the linker's default, 64 KB, is less than a
debug build's render needs: past its end it overwrites what lies beyond, and
the program fails later somewhere else - in the allocator, or at an
`unreachable`. Placed first, a stack that runs out leaves memory at once, and
the program stops where it overflowed.

## The environment

The page tells the core it stands in a browser, and on what: where its user
points by touch (`pointer: coarse`), a phone or a tablet by the screen's
smallest width, as the host layer decides it for every touch screen
(`FormFactor.touchScreen`); else a desktop. It tells too whether the user's
system is dark or light, and the accent the browser draws its own controls
in - the system's `AccentColor` where the browser knows one, else its own
blue; a change of the appearance renders the application again in the other,
the accent read again with it.

It tells the user's locale as the browser has it: the language the user put
first and every language after it (`navigator.languages`), its region - the
likeliest the browser fills in where the user named none - the local zone,
a 24-hour clock where that language's hours run from 0, the week's first day
where the browser says it (Sunday where not), and the writing's direction.
The browser says nothing of measures: they are metric but in the three
countries of none - the United States, Liberia and Myanmar. The relay hands
over the browser's words; Swift decides (`WebEnvironment.locale`). A browser
that names no language leaves the locale untold: the clock, the week and
the writing's direction are the language's, and none is invented in its
place; an empty entry in the list of languages is none. Swift tells
the locale again as the user's languages change, and as the page comes back
to the front, since the browser tells no change of the zone ([facts read again
at the front](../../host/runtime.md#facts-read-again-at-the-front)). So the
library's words - a chrome's own buttons, a dialog's answers - stand in the
user's language.

What the user asked of motion and contrast is the browser's media queries,
`prefers-reduced-motion` and `prefers-contrast: more`, told again as either
turns. A page is told of no screen reader and no scale of the system's words:
it reports none, and a scale of 1, as a platform that cannot tell does.

## One frame

`WebFrameClock` asks for the browser's display frames with
`requestAnimationFrame`, one at a time, while something holds it: each frame
runs the display cycle at the frame's time, and asks for the next while still
held. Its time is the page's monotonic clock in milliseconds.

## Probes

`?STATEUI_PROBE=1` in the page's address makes the relay time what the page
spends, second by second, and write it over the page - bottom left, the
words passing touches through - and to the console: the frames the browser
drew and how many came over 25 ms apart; the time in Swift a frame and an
event, the frame's share spent in the page's own calls and how many; the
reads of the layout - every box, size, place and computed style read on the
page, whoever reads it, an event's place included. Time in Swift low while frames come late is the
browser's own work - styles, layout, painting - not StateUI's. Without the
parameter nothing is wrapped and nothing is timed.

## Acts

The acts every host performs are the host layer's (`HostActPerformer`); the
page answers what it is asked through `WebActToolkit`. The time of day is the
browser's `Date`, the local zone its `Intl` zone, and a zone's offset from UTC
the one the browser writes for it at noon on the day asked - a zone it does
not know has none, and the act fails. A word for a screen reader goes to one
polite live region of the page's, emptied first so the same words are told
again. The on-screen keyboard goes down with the focus of the field holding
it. The focus goes to an element's view, or the first in it that takes it.
A request is the browser's `fetch`, its method as written; fetch refuses
CONNECT, TRACE and TRACK ("HTTP method is unsupported"), which fails the
request with that reason: `sendRequest` stands ☑️ in the register.

A kept value stands in the browser's storage for the page's site, under the
application's name, in the host layer's text (`KeptValuesText`): a key read
as its first state is made, the text written whole as one changes. Where the browser keeps
nothing - a private window, storage turned off - the value lives as long as
the page. A scene's kept values stand beside them in the host layer's text of
the scenes (`SceneKeeper`, `KeptScenes`), written as they change and as the
scenes do: the page's next start brings its scene back with them, where
another host's next launch would.

A question for the user is the browser's modal dialog
([pages](pages.md#questions-for-the-user)), held by the acts' part of the
page until the user answers it: the host layer shows one at a time. An ItemsView's scroll to an item is
its own ([items](items.md#scrolling-to-an-item)).

## A link opened

A link into a page is its address with a fragment: told as the page starts,
where it carries one, and each time the fragment changes (`hashchange`). The
query stays the environment's (`?STATEUI_TALLY=1`), and the page's own address
with no fragment is a start with no link. A fragment's move is never the way
back: the browser moves its history for it too, and the host takes a move of
its history for its way back only where the fragment stayed.

## A link into the page

A `Link` whose address is a fragment - `#sample/tap`, the application's own
link on the Web - stands as the page's own address: its `href` written as it
is, and followed by the browser in place as it is clicked, so the fragment
moves and the page hears it as [a link opened](#a-link-opened). Every other
address the host layer opens as a launch does, in place of the browser's
following, and only where it names a scheme the page may open.

## The clipboard

The clipboard is the browser's: words are written as the page's text, and
read through the browser's own permission, the act answered once the browser
answers - its words, nothing where it holds none, or why it refused. A page
without clipboard access fails the act. Both reading and writing await the browser’s response.

## Sharing

What the user shares is the browser's share sheet, where it has one: the words
as the shared text and the address as its URL. A resolved promise gives `.completed`. The browser's
`AbortError` gives `.cancelled`. Other errors and a missing sheet fail the act.

## Files

A file dialog is the browser's own, waiting its turn among the questions
([files](../../host/runtime.md#files)). One that opens is a file input of
every kind's extensions, clicked while the user's press lets the page ask -
its `change` answers the files, its `cancel` none. A save takes its contents
first: where the browser has a save dialog (`showSaveFilePicker`) it offers
each kind under its caption with the act's name, writes the contents where the
user said and answers the file - none where they cancelled, and a write that
fails fails the act with its reason, never as a cancel; elsewhere the browser
downloads the file under the act's name, which no dialog answers, and the act
answers the file at once. A chosen file is kept by the relay under a number of
its own - a `File`, or the handle of the one saved - which is its address; the
page holds it while it runs, and reads it as the browser hands it.

A file or an address is launched in a window of the browser's own, opened at
once while the user's press lets the page open one - a file's sent there as
it is read; each answers whether the browser opened it. An address opens
only where its scheme is a page's, mail's, a call's or the relay's own file's
(`http`, `https`, `mailto`, `tel`, `blob`) - read as the browser reads an
address, its spaces and controls at the ends and its tabs and line breaks
anywhere dropped - decided in Swift: a `javascript:` or `data:` address would
run its script in the application's origin, one with no scheme opens nothing.
A file downloaded or launched goes to the browser at a `blob:` address of
the page's own, which keeps the file alive while it stands: the relay holds
the last one alone - the browser may still be reading it - and lets the one
before go as it hands over the next.
On a page a test drives (`stateui.holdsFiles`) the
relay shows no dialog and opens no window: it holds the dialog for the test
to answer from its own files, by name, and records what it would open.

## Motion

A property travels on the page where its view presents it: the host layer's
surface (`TravelingProperties`) names what, element type by element type, and
each frame's value is written as the element's style like any other. A
window's place and size arrive at once - the browser keeps its window. Where
the user asks for less motion (`prefers-reduced-motion`), everything arrives
at once, as on every host.

## The window

The browser's window is one window: the first window element the tree holds is
shown in the page's whole room, a grid of one cell that the page's arrangement
fills, and the page the user sees names the browser's tab.

The window's phases are the page's, told to the host layer's lifecycle
(`SessionPhases`) as the browser tells them: the window is put away
while the page's tab hides - it stops, and resumes as the tab shows - and it
is in front while the page holds the keyboard; the browser leaving the page
ends it - but a page the browser keeps to come back to, its back-forward
cache (`pagehide` with `persisted`), is only hidden, and stands again as the
browser shows it (`pageshow`): ended there, it would come back after
cleaning up as it went. The page tells what it stands as once as it starts,
in a task of its own, so the window hears it was made before it hears it is
in front.

## The conformance run

The conformance suite runs in a browser, headless: its cases need the
browser's own layout, focus, dialogs and input, which the host's own tests in
Node have none of; the host's tests that run a host run in the browser too. The suite's program is a WebAssembly module of its own,
started by the same relay with its `suspends`: its `main` runs through
`WebAssembly.promising`, and the driver's imports that wait - a frame of the
page's, a question to the controller beside the browser - are
`WebAssembly.Suspending`, so a case written as one synchronous run sets itself
aside while the browser goes on, its events reaching Swift as they do on any
page. The controller drives the browser over its DevTools pipe: the user's
input is the browser's own - the mouse, the keys, typed words - and it reads
and writes the repository's files, the verdicts among them, which the page
cannot reach. A file dialog is the relay's, held on the test's page and
answered from the test's own files, what the page would launch is the relay's
record, a drag between views is the DOM's drag events the driver dispatches,
and a window's phases are the notices the driver gives - a member proven
through them is the host's own, ✓, whatever element the act is done on. A
keyboard a case stands the page under is told the host as a phone's browser
tells it - the visible part of the page that much shorter than the page's
viewport, at its own scale (`WebRuntime.viewportMoved`) - and a case that
told of one leaves none to the next.

The run's browser samples no allocation
(`--disable-features=GwpAsanMalloc,GwpAsanPartitionAlloc`). Chrome turns its
memory sampler on in a process it picks at random, and records the stack of
each allocation it samples; on Linux that record scans past the last frame it
finds, as far as the thread's own stack goes. The suite's `main` runs on a
WebAssembly stack of its own, which ends long before: the scan reads the
guard page behind it, the renderer ends with a segmentation fault and the
controller is told the page crashed, at whichever class the sampler met.
With no sampler a run is the same every time. An application's program runs
on the thread's own stack - `start` without `suspends` - where the scan ends
as it should.

The driver measures an element where the mouse will find it. The mouse
reaches the page a moment after the measure - the controller's answer, then
the browser's own input - so what still moves is measured once it has come:
every picture loaded and standing at its size, and every animation of the
page's that ends, on the element or on one holding it, changing where or how
large it stands - a sheet rising, a page arriving, a question rising as it
opens (`stateui.still`). A press aimed at a button on a sheet still rising
lands where the button stood, and an answer pressed on a question still
rising answers nothing: the question stays open, and the next answer is
taken for it.

Before activating a control or reading a toolbar's overflow, the driver
waits for the layout's children to reach their places. A moving sibling
can cover the button between press and release even when the button
itself stands still. StateUI moves these views on its own frames, so
the browser's animation list cannot tell when they stop. A test that
advances its clock by hand chooses the moment of input itself.

A click is aimed as the user aims it: the driver clicks an element once its
middle is the element's own, waiting while something still moving stands over
it. A click whose aim never lands - the element stands outside the window, or
something else stands at its middle - is not made: the driver throws
`MissedAim`, naming the element, its middle, the window's size and what stands
there, and the case fails by it rather than going on with a click that reached
nothing. An element that takes no pointer itself
([what takes no input](input.md#what-takes-no-input)) is clicked through
where it stands in the window, the click going to what lies under it. A
window's menus are read as its bar offers them, behind its More - none where
the bar shows no More, which no user can click.

XCTest's own loop runs on Swift's cooperative executor and awaits MainActor
between its tests. Once a host runs, MainActor's executor is the UI thread's,
which only an entry of the page drains, so a task of the suite's own drains
it from the cooperative executor and lets the page go on a frame where nothing
waited; without it the cooperative executor finds nothing left to run after
the first test and ends the program.

A case's host is the page's one runtime, made anew in place of the one before
it, its frames at the case's test clock where it gives one: a clock wound by
hand takes no frame of the browser's.

## The module's size

A page downloads the application's module before anything shows, so its size
is the Web's first cost. A release head [compiles for size with `-Osize`,
links without DWARF and compacts relocations](../../tooling/web-heads.md#the-build). It keeps the
name section so a trap still names its functions. A server sends the
module compressed. The size that counts is the module gzipped.

`stateui repo web-size check` builds each application's release head
and holds its module, gzipped at level 9, within the application's budget -
HelloWorld's and the Gallery's - and CI runs it after the Web tests. A module
past its budget fails the run: what grew it is found, or the budget is raised
in the same change, with the reason. One a twentieth or more under its budget
says so, and the budget comes down with it, so a gain stays won.

`Date` in the pickers of a moment is some 36 KB of it, compressed, in every
application: `FoundationEssentials` is linked for the type alone, and nothing
of the library calls its calendar, its formats or its coders, which would be
megabytes. What an application's own `import Foundation` brings is its own
([what it weighs on the Web](../../../concepts/dates-and-time.md#what-it-weighs-on-the-web)).

A generic function is compiled once for each type it is called with. One
the library calls with every member's or every contract's type - a hundred
of them - keeps its body non-generic behind a generic call that only names
the type (`Node(contract:)`, `WornMembers.takes`, `ContractNames.claim`, a
state's write asking `HandlerRun`): the body stands in the module once, not a
hundred times.
