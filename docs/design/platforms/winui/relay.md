# The relay

Swift does not call WinRT's own interfaces. Beneath the WinUI host stands a
C++/WinRT relay, the package's C++ target `CStateUIWinUI`, behind plain C
functions its header declares - one set per family of controls, so the host
and the relay are each held to the types by their own compiler. SwiftPM
compiles it as C++20 over the projection the stateui tool generates; it links into
the host's library.

The relay holds only what Swift cannot do: WinUI's subclasses - the
application, the panel every layout is, the canvas a drawing is replayed on,
the figure a shape is drawn in, the acrylic backdrop, the factory an
ItemsView's cells come from, and the automation peers assistive technology
reads - the events, the post onto the UI thread's queue, the frame's event,
and what a test reads of the screen. A call from Swift into C costs a
nanosecond, and a setter through the relay a few hundred more than the same
setter in C++: the crossing is nothing next to the work it asks for.

## The C surface

A handle is a WinRT object's default interface, `AddRef`'d, which the host
lets go of with `stateui_winui_release`. A handle is read back as the type it
was made as with no `QueryInterface`, or as any of its interfaces with one.
No C++ exception leaves a function of the relay: each catches whatever its
body throws - WinUI's, the standard library's, any other - says what failed
and why on standard error (`report`, which names each kind), and answers
nothing, false or 0, leaving the object as it was. An exception crossing the
C boundary ends the process where nobody can say why; a guard reads every
function of the relay for its catch (`testNoCppExceptionLeavesTheRelay`).
The same holds for every handler the relay gives WinUI - an event's, a
queued job's: WinUI calls it from its own loop, and an exception leaving it
is stowed and ends the process. Each goes through `guarded`, which reports
what it caught the same way (`testNoCppExceptionLeavesARelaysHandler`).

A WinRT object the relay keeps for the process beside WinUI - a watcher of
the screens, the system's settings - is made with `new` and never destroyed:
a static one is destroyed as the process exits, after WinUI is gone, and
Windows ends the process there. The test thread's WinUI itself is the one
exception: destroying its statics as the process exits is its shutdown
(`testTheWinUIRelaysDestroyNoWinRTObjectAtExit`).

## A shared vocabulary

What crosses the C boundary as a choice among a few - a question's kind, a
press's phase, a menu entry, a list's shape - is a named enum of the C
surface, never a bare number. Two kinds stand there. One that is the
relay's own is `STATEUI_CLOSED_ENUM`: Swift imports it as an enum of its
own, the host maps StateUI's meaning onto it in an exhaustive `switch`, and
the relay switches over its members by name - a case either side adds
fails to compile on the other. One that mirrors a Swift enum whose raw
values cross as plain numbers - `GesturePhase`, `TextAlignment`, the
host layer's drawing and curve kinds, which an array of numbers carries -
says so on the line before it, `// Swift: <Enum>`, and
`RelayVocabularyTests` holds its members name for name and number for
number with that enum's cases. A relay `switch` over a mirrored stream
keeps a `default` for a number no member names and is compiled with
`-Wswitch-enum`, so every member still has its case.

## The callbacks

The host hands the relay one table of functions, which the relay calls on the
UI thread: WinUI stands, a turn landed, a frame, a panel's measure and
arrange, a click, a switch's turn, a slider's move, a field's words and its
Return, and the rest of what WinUI tells - a scroller's move, a choice, the
environment, a question's answer, files, a drag, a menu's item, the focus, a
window's state and its closing, an ItemsView's cells and selection. Every one
is set - the relay calls them unchecked, and an empty one is a jump to
nothing.

## A view and its number

The relay knows a view by the number the host gave it when it made the
element, and calls back with that number; the host finds the live view by it,
and a view that has left answers nothing.

## What a test reads

The relay's general reader for tests, `stateui_winui_read(element, name)`,
answers what WinUI holds of the element's property of that name, as words - a
color as #AARRGGBB, a number, 0 or 1, sides and corners as four numbers - or
-1 for a property the element has none of. Beside it, `stateui_winui_question`
reads the dialog showing over a window; and a
reader each answers what one property cannot say - a window's frame
(`stateui_winui_window_frame`), a text's runs, a list's choice, its mode and
a row's name, a title bar's words, a slider's steps, a field's facts. A test
reads the control; it never asks the host what it wrote.

A file dialog is Windows' own window, on a thread of its own:
`stateui_winui_file_dialog` reads whether it opens or saves, and
`stateui_winui_answer_file_dialog` types the paths in its field for a file's
name and presses its button, as a user does. What the screen reader was told
and what was launched the relay keeps nowhere: the host's act and file
toolkits keep them while a test asks (`announcedForTesting`,
`holdsLaunchesForTesting`), as every host's do - a launch held never reaches
Windows - and keep nothing for an application.

## The compiler the library expects

Visual Studio's C++ library refuses, by a static assertion, a Clang older
than the one its own Visual Studio ships - MSVC 14.52's every Clang below 22,
`error STL1000: Unexpected compiler version`. The Clang that compiles a relay
is the Swift toolchain's, 21 in Swift 6.4, which reads those headers past the
check. So every C++ target that includes the library - the host's relay, a
backend's, an application's own - defines
`_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH`, the library's own switch for its
check, in its manifest: a define there reaches every road into the build, the
stateui tool's, SwiftPM's alone and the editor's index. It stands while the
toolchain's Clang is older than the library expects.
