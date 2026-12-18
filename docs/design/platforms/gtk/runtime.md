# The GTK runtime

The GTK host is the runtime every host shares
([the runtime](../../host/runtime.md)), over GTK 4 and libadwaita: the host layer
supplies the mounted tree, the patch intake, the pump, the
animator, the state channels and the display cycle, and the GTK half supplies
what only the toolkit can - the frame signal, the doorbell's post, the
widgets, their layout, and the window around them. It is Swift alone: GTK's
API is C, and Swift calls it as it stands ([the C API](c-api.md)).

## The GTK runtime

`GTKRuntime` holds the host layer's runtime (`HostRuntime`), which holds the
elements every runtime holds alike: the core link, the intake, the mounted
tree whose native halves are `GTKElement`s, the pump, the animator and what
follows it, and the display cycle on GTK's frame clock. It is the runtime's
`RuntimeToolkit` - after a render that touched the chrome, and a frame that
moved it, it shows the window.

A view is let go of in the turn after its element left: its `deinit` is
`MainActor`'s, and a release outside a task's context puts it in the UI
executor's queue, which posts a turn. The view takes its widget out of
its panel and drops the reference it held.

## Starting

The head's `main` registers the application and hands the thread to
`GTKHost.run()`. It reads the `stateui.json` the head carries beside its
program - the application's identifier, name, version and build - makes an
`AdwApplication` under the identifier, gives GLib the name shown and the
windows' icon the identifier, and runs GLib's main loop on the thread until
the last window closes, then ends the process with the code GLib's
application ended with - a refused start, an unknown option, its own: `run`
never returns (`Never`). The application's first activation calls the host,
whose first act is to claim that thread as the UI thread: `claimUIThread()`
makes StateUI's UI executor `MainActor`'s and drains it there. The
identifier is the one the desktop knows the application by, and GTK keeps
one instance of it: a second launch activates the first, which brings its
window forward. A program standing without the file runs unnamed.

A test process runs no main loop: it starts libadwaita, registers an
application of its own so windows have one to belong to, and turns GLib's
loop itself. A window a test opens may stand behind another, and the desktop
draws such a window no frames, so a test lays a window out by raising its
surface's `layout` signal at the surface's size - the call a frame's layout
makes - rather than by waiting for a frame.

## The doorbell

A turn is posted to the main loop with `g_idle_add_full` at
`G_PRIORITY_DEFAULT` - input's priority, above GTK's redraw - so a turn's
render lands before the next frame is drawn. The host gives the core that post
at its start (`CoreLink.postTurns`), and the core makes it from any thread -
GLib's post is thread-safe: on the UI thread for work it made - a state
written, an act sent - and on the thread that queued a job, a handler's resume
or a post among them. No thread of the host's waits.

## The main queue

GLib's main loop watches libdispatch's main queue's eventfd
(`g_unix_fd_add`) and drains the queue as it is readable
([the main queue](../../host/runtime.md#the-main-queue)); the host watches it
once, as it starts.

## One frame

The frame clock adds a tick callback to the window while something holds it,
and removes it when nothing moves. GTK calls it once for every frame it draws
the window in, at the display's rate, before the frame's layout, so what the
frame moves is drawn in that same frame. The runtime's time is GLib's
monotonic clock, in milliseconds. The clock holds the window it ticks with
until it moves on: the roster lets a closed window's controller go before
the clock follows another window, and the tick comes off a window still
there.

## The window

Every window element the tree holds is shown in an `AdwApplicationWindow` of
its own, in the tree's order, by the host layer's roster (`WindowRoster`): a
window new in the tree opens, one gone from it closes. Its arrangement of
pages is the window's content: a page shown by itself in a frame whose header
bar is the window's title bar, an arrangement as it stands, its pages
carrying their own ([pages](pages.md)). A window is presented the first time
it shows something while its scene shows it, and told it was made once, in
its turn. Every window is one of its own, and a window its scene hides while
another is in front is hidden. A word to the screen reader and the
way back go to the window the user is in: the one activated last; a question
goes over the window that asked, that one where it names none.

## A window's frame

A window opens at 560 by 440, as a desktop host's window does, or at the size
the window element says, which a window already open takes too. Its place is
the desktop's: GNOME places its windows itself, and GTK 4 asks no place of
it. The user may make it no smaller than the element's smallest size, or
GNOME's own - 360 by 294 - where it says none. GTK 4 gives a window no
largest size.

## A window's life

What GTK tells of a window goes to the host layer, which settles what it means
for the application, its scenes and its windows ([the application's
phase](../../host/runtime.md#the-applications-phase)): whether the window is
active, and whether it stands minimized - a Wayland desktop says nothing of
that - told again only where one of the two changed: a surface tells every
change of its state, its tiling and its focus among them. A window the user
closes - its close button, Alt+F4, GTK's close request - is heard by it and
its scene as it goes ([a window the user
closes](../../host/runtime.md#a-window-the-user-closes)); one the tree or the
host closes tells nothing. A window let go of tells nobody it went: its
handlers leave before GTK destroys it.

The close request's answer is the window's stay: the handler asks the host
layer's rule ([a window asked before it
closes](../../host/runtime.md#a-window-asked-before-it-closes)) and answers
`TRUE` - stop - where a page of the window is asked first. The tree's own
`gtk_window_close` raises the same request, and passes it unasked: the window
is marked closed before the call.

## A link opened

The application handles `open` (`G_APPLICATION_HANDLES_OPEN`): started with a
link, it starts as an activation would and hears the link; a second start with
one hands it to the first through GApplication's own uniqueness. The desktop
finds the application for a scheme by its entry's `MimeType`, which
`stateui install` writes from the head's `Platforms/GTK/link-schemes`.

## The environment

As the host starts it tells the core what it stands on: a desktop, Linux, the
machine's model and maker as the kernel reads them, the host's name, the
system's version, whether the machine is virtual; the application's name and
its identifier. It tells the core what may change, and again whenever the
desktop says one did, through the host layer ([the
environment](../../host/runtime.md#the-environment)): the desktop's style -
dark or light, as libadwaita's style manager reads it from the desktop's
settings - and its accent, the color libadwaita's `accent` class gives words
to a label made for each reading (a label kept stands in no window, where a
change of the rules never reaches it), read again as the style turns and,
where libadwaita offers the user an accent to choose (1.6 on), as it changes; the locale - the language and region GLib
reads from the environment, the local zone, and the clock, the first day of
the week and the measures of the C library's locale, the week's first day
read as GTK's own calendar reads it, the direction GTK writes its
language in, and the user's languages as GLib's locale names in order, each
a tag said once without its codeset and modifier, the C locale none
(`GTKEnvironment.languages`); the power - UPower's display device, whether the machine
is on mains, and whether the power profiles save energy, no battery where
UPower stands nowhere; and the network - GIO's monitor, and the kind of
connection NetworkManager calls the primary one; and the accessibility
settings - less motion where GTK's animations are off, libadwaita's high
contrast, GNOME's screen reader where the desktop keeps that setting (none
elsewhere), and GTK's text scale - each watched. The local zone has no notice
GTK hears: it is the one `TZ` names, else the machine's as it stands - one
reader for the locale, the clock and a local offset (`GTKEnvironment.localZone`),
GLib keeping its own local zone from its first reading - read again as the
application comes back to the front ([facts read again at the
front](../../host/runtime.md#facts-read-again-at-the-front)). Once the first window stands it
tells the screen it stands on: its size in pixels, its scale and its refresh
rate - read again once another window is first (`WindowRoster.update`).

## The suite's desktop

The host's suite meets one desktop on every machine: the stateui tool pins
libadwaita's accent (`ADW_DEBUG_ACCENT_COLOR=blue`), a desktop whose user
chose one, as GNOME's from 47 on - where the application's own accent does
not apply - so a machine with no desktop's settings, a CI container, gives
the verdicts a desktop gives.

## Acts

The acts the application calls are performed after each turn's render by
the host layer's performer ([acts](../../host/runtime.md#acts)) - a reply or
a failure with its reason, one question at a time - over GTK's part of them,
its act toolkit. The time of day is GLib's local time; the zone is GLib's
local zone, an IANA name; a zone's distance from UTC on a day is GLib's,
taken at the day's noon, so the day decides summer time, and a zone GLib
does not know fails the act. The screen reader is told through the window,
GTK's own announcement. The focus is put on the view the act names, or the
first control in it that takes it, and taken off by leaving it nowhere,
which GTK allows. The keyboard GNOME shows on a touch screen stands for the
field holding the focus, so taking it down lets that field's focus go, and
answers whether a field held it.

## The input method

GTK hands a field the keyboard through its input method, which on Wayland
binds the compositor's text input only when the compositor answers the first
field of the process. GTK 4.22 keeps a field gone before that answer as the
method's current one after it is freed, and the compositor's next word
reaching it ends the process - a prompt a test answers at once, or a focused
field an application drops in the same turn, meets it. So the window waits
for that answer as the first field on its display takes the keyboard -
`gdk_display_sync`, one roundtrip on Wayland - and no field can go before it
(`GTKInputMethod`). Only the process's first field meets the defect, so its
test proves it run alone.

## The clipboard

The clipboard is the display's `GdkClipboard`: words are set on it at once,
and read through GDK's asynchronous read, the act answered once it returns -
nothing where it holds no words.

## Sharing

GNOME offers an application no share sheet: a share fails with that reason.

## Questions for the user

A question - an alert, a confirmation, a choice of actions, a prompt - is
libadwaita's `AdwAlertDialog` over the window, kept under a number its
dialog's answer comes back with until the user answers; a number is one
across the process, so an answer that arrives after its runtime has gone
answers nothing of another's. The host layer shows one question at a time,
as a desktop's sheets are, so a question asked while one shows waits for it
to close. A
question's cancel stands first, as GNOME stands it, and a choice of actions
is a button an action, in order, the dangerous one marked: the place of the
one pressed is the answer, and the cancel - Escape among the ways - answers
that nothing was chosen. Each response is named by what it answers
(`accept`, `cancel`, `action-<place>`). A
prompt's field takes the placeholder, the most characters and the keyboard
its purpose asks for, holds the keyboard as the dialog shows, and Enter in
it accepts. Its bound counts characters, as a field's does - only those that
fit go in, from its first words, a key and a paste alike (`InputWordsArithmetic.fitting`)
- never GTK's own `max-length`, which counts Unicode scalars and would cut an
accent from its letter.

## Files

A file dialog is GTK's `GtkFileDialog` - the desktop's own dialog, through
its portal, where the session has one - over the window that asked,
waiting its turn among the questions ([files](../../host/runtime.md#files)).
One that opens shows every kind's files under one filter; one that saves
offers each kind under its caption, the first chosen, and suggests the act's
name. A chosen file's address is its path. GIO writes a save's contents,
replacing what stood there, and reads a file, each beside the UI thread; the
file is answered once its contents stand written, or the act fails with
GIO's reason. A dialog dismissed answers nothing. A file is launched by
`GtkFileLauncher`, an address by `GtkUriLauncher`, each answering whether an
application took it; an address with no scheme is taken by none. A test
holds the dialog and the launches back in the host, which records them.

### Replacing a document

A chosen document's new contents are written by GIO's replace, which writes
the file whole beside it and renames it over: a write that fails leaves the
file as it was. So GIO's error says the outcome - permission denied is
`readOnly`, not found `accessLost`, anything else `failed` - and never
`outcomeUnknown`, which would send the application to check a file nothing
touched.

## Kept values

The desktop keeps no store an application can use without a schema
installed, so the host keeps one of its own: `kept values.txt` in the user's
state folder, in a folder named by the application's ID, in the host
layer's text ([kept values](../../host/runtime.md#kept-values)). A key is
read from it as its first state is made, through the reader the host gives
the core as it starts; a key's new value writes the whole file
again, beside the old one and then in its place, so a failed write leaves
the old. The desktop restores no windows, so the application's scenes are
kept beside them, in `kept scenes.txt` ([kept
scenes](../../host/runtime.md#kept-scenes)): at the next start each window kept
comes back as its kind for its value, its scene with the values it kept.

