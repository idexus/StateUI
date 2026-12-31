# The Android runtime

The Android Views host is the runtime every host shares
([the runtime](../../host/runtime.md)), over Android views: the host layer
supplies the mounted tree, the patch intake, the animator, the state
channels and the display cycle, and the Android half supplies what only the
toolkit can - the frame signal, the doorbell's post, the views, their layout,
and the activity around them.

## The Android Views runtime

`AndroidRuntime` owns the runtime's elements, as every runtime does: the core
link, the intake, the mounted tree whose native halves are `AndroidElement`s,
the animator and what follows it, the display cycle, and the frame clock. Its
turn is the one every runtime keeps: the jobs a resumed handler left, a
pending display cycle, a render when the core needs one, the handlers the
render created, and then the acts - on the interface their handler has just
changed. A turn asked for inside a turn runs when it ends, and an event raised
while a patch applies waits for the patch.

The window is the activity's. Its content is an empty root that keeps out of
the system bars; the host shows the first window's page in it.

## Starting

The activity loads the head's library - named by the manifest's
`stateui.library` - whose `JNI_OnLoad` names the application and registers
the host's natives. Its `onCreate` then starts the host on the UI thread. The
first thing the start does is claim that thread as the UI thread:
`claimUIThread()` makes StateUI's UI executor `MainActor`'s and drains it
there, and every native call after it asserts that isolation rather than
assuming a thread.

## A later activity

The process outlives its activity. Android makes an activity again - for a
new configuration - while the scene stands, and every connection makes
another independent scene, so a later activity takes over the scene the one
before showed, with its state: the previous presentation ends, whoever awaits a
change or a movement of it answered
([a presentation that ends](../../host/runtime.md#a-presentation-that-ends)), its tree letting go of the
old activity's views, and a runtime of the new activity's own, whose intake
holds no message yet, asks for the whole tree, and the scenes kept pass to
it. An activity that handles a new density itself - the display's size,
another screen - takes the same road in its own root: pixels a point are read
once, at a runtime's start, so a new density makes the window again at it.
Back finishes the activity: the user closed its window, which hears it is
going, and its scene that the window closed, and the scene ends with it. The
launcher's next activity finds none standing: the scenes kept come back, as
for the first activity.

## The doorbell

A turn is posted by writing an eventfd that the main looper watches; the
looper's callback runs it. The host gives the core that write at its start
(`CoreLink.postTurns`), and the core makes it from any thread: on the UI
thread for work it made - a state written, an act sent - and on the thread
that queued a job, a handler's resume or a post among them. No thread of the
host's waits for a turn, and nothing on the path enters the JVM.

## The main queue

The main looper watches libdispatch's main queue's eventfd beside the
doorbell's (`ALooper_addFd`) and drains the queue as it is readable
([the main queue](../../host/runtime.md#the-main-queue)). The library loads on
the UI thread - in the activity's creation, and in the test runner's - so the
queue is bound to it.

## One frame

The frame clock asks the UI thread's `Choreographer` for one frame at a time
while something holds it, and none when nothing moves. Its callback runs in
the display's frame, among the frame's animations and before it lays out and
draws, so what the frame moves - a value, a place, a size - is drawn in that
same frame. A frame signal of its own beside the toolkit's would run its work
outside the toolkit's frame: the views it changes wait for the toolkit's next
frame, and every other frame of the display is lost.

The frame's time is `CLOCK_MONOTONIC` in milliseconds, the clock the
choreographer stamps its frames with, so a frame's time and a patch's time
are on one clock.

The choreographer's one callback reaches the one current clock, whichever
clock asked for the frame. A test's hand-wound clock takes none of them: a
frame an earlier clock asked for, stamped on the monotonic clock, would carry
the runtime's time - which never runs back - far past the test's, and every
animation after it would stand still at its start.

## Print reaches logcat

An Android application's standard output goes nowhere. The host points stdout
and stderr at a pipe whose reader writes each line to logcat under the tag
`StateUI`, so an application's `print` reaches the log the scripts follow.

## The environment

What the device, its display and the application are is read as the host
starts and whenever the activity's configuration changes, each group of
facts in one call: the model, the maker, the device's name and Android's
version - the name its user gave it in Settings, which tells one terminal of
a model from another, else the model's code name; the display's
size in pixels, its density, rotation and refresh rate; the application's
name, package and version. A device whose smallest width is 600
density-independent pixels or more is a tablet, any other a phone - the host
layer's rule for every touch screen, the Web's too. The relay hands the
device, the locale and the network as the words and numbers the host layer
reads for every relay ([The environment](../../host/runtime.md#the-environment)). The
system's dark or light theme is read with them, and the activity is made in
the matching one: a change of theme makes Android create the activity again,
and the new one takes the scene over, its controls drawn in the new theme.

The application's own theme (`application.theme`) is its night mode.
From Android 12 the system holds it (`UiModeManager.setApplicationNightMode`)
and makes every activity again in it. Before 12 the host holds it as the
system would: an activity is made with its configuration's night overridden
(`applyOverrideConfiguration`, as its base context is attached, before any
resource is read), and a change makes the activity again. A StateUI activity
is made again at any other night, its manifest's `uiMode` or not: a native
control takes its theme only as it is made. An activity of another kind
whose manifest takes the change itself - the test runner's, whose instance
the runner holds - is told the new configuration instead.

The theme outlives the process: from 12 the system keeps it, before 12 the
host (its own preferences, `stateui.host`), so the next start's first
activity is made in it - an application says its theme as it starts, after
`onCreate`, and the activity would otherwise be made in the system's and at
once again. Once the first render is over, an application that said none
gets the system's back: it holds a theme only while it says so.

The user's locale, the battery and the network are read with them and again
whenever one changes: the activity watches the zone, the clock, the battery,
its saver and the default network from its creation to its destruction, each
change read whole in one call per group. A change of language creates the
activity again, so the locale - its direction with it, and the user's
languages as the configuration's locale list in order - is read as the new
one starts. The network needs `ACCESS_NETWORK_STATE`, which every head's manifest
asks for; without it the network is reported unknown.

The accessibility settings are read with them: less motion where the
system's animations are off - the runtime's own reading for its motion -
more contrast where Android says the user raised it (Android 14 on; none
before), TalkBack where touch exploration is on, and the configuration's font
scale. TalkBack, the animations' scale and the contrast are watched as the
rest are; the font scale comes with a configuration change. Android tells
some of what is watched on a thread of its own - the animations' scale on a
binder's - so every change reaches the host through one door that hands it to
the UI thread first (`StateUIEnvironment.changed`): the host reads it on the
main actor alone.

## The activity's lifecycle

The activity's resume, pause and stop are its one window's state - activated
in front of the user, neither, off the screen - which settles into the phases
of the application, its scene and its window by the host layer's rule ([the
application's phase](../../host/runtime.md#the-applications-phase)): each
rendered before the next is heard, and a window shown again after it stopped
is active or inactive again. The window hears it was made as the host layer
shows it, once; and it is going, and its scene that it closed, only when the
activity finishes, not when Android makes the activity again for a new
configuration. Nor does it hear the pause and the stop the activity goes
through on that way (`isChangingConfigurations`): the next resumes at once,
and a window heard stopped would end what an application ends there - a
shared terminal's session, at every change of theme. The window's title - the visible page's that names it, else
the window's own, as the host layer's chrome says it - is the activity's, and
the label its task shows among the recent ones.

## Back at the root

Back with no way back - no page to pop, no sheet, no drawer - finishes the
activity: the window's user closes it. A pushed page without a way back is not
that root and holds Back ([the way back](../../host/pages.md#the-way-back)). Where a page of the window is asked
first ([a window asked before it
closes](../../host/runtime.md#a-window-asked-before-it-closes)) the host takes
that Back, the activity stays, and the request goes to the core. From
Android 13 the system asks the host only while a callback is registered, so
`refreshBack` registers one while the window is asked too. It reads the window
on the renders that touch the chrome, and a page that comes to be asked, or no
longer is, touches it (`WindowCloseRequestTests`). While the callback stands
the system shows no back-to-home preview of its own: a page that answers for
its window holds Back at the root for as long as its answer is written,
whatever it would answer.

A window the tree lets go - its pages agreed, or the application closed it -
finishes its activity (`finishWithItsWindow`), once, where the context is the
library's activity. An activity taken off the recent tasks is not asked: the
system gives no request to hand over.

## A link opened

An activity hears a link as the intent it is started with, `ACTION_VIEW` - not
again when it is made anew for a new configuration - and as a new intent while
it runs (`onNewIntent`), the activity `singleTask` in the head's manifest so the
running one takes it. An application's own activity subclasses
`StateUIActivity`, calling `super` where it overrides.

## Acts

The acts the application calls are performed after each turn's render and
answered, a reply or a failure with its reason, so no caller waits on an act
nobody performs. The time of day, the zone and a zone's distance from UTC are
the platform's, each one call; the screen reader is told through the window's
root; the focus is put on or taken off the view the act names, a text field
bringing up the keyboard. A question for the user - an alert, a confirmation,
a choice of actions, a prompt - is the platform's own dialog, a prompt's field
holding its bound in characters by the host layer's rule - asked of it as the
words change, as every field's - not in UTF-16 units: its call waits
under a ticket the dialog hands back as the user answers, and a dialog
dismissed any other way answers that it was not accepted. A script run in a
web view waits the same way, until the page answers. The acts are the
process's, not an activity's: a question asked, a document chosen or a
script run outlives the activity it began in, which Android makes again for
a new configuration, and acts in the one standing now. An activity made again
takes its dialogs away unanswered, and the next asks the question showing
again; the document picker stands in an activity of its own, which answers
the next. An activity finishing answers every question and picker still
waiting as dismissed (`HostActPerformer.dismissAll`), so the process's next
activity finds none before what it asks - once its window closed, as every
host answers what stood over a window gone: the caller's run went with the
window, so it hears the answer and changes nothing, every time. Answered
first, the resumed caller raced the window's going, and wrote or did not by
the threads' timing. A ticket
is one number across the process, and an answer from a dialog that went
answers nothing.

## Requests

A request has one native record from before its worker starts until that
worker ends (`StateUIRequests`). The record holds cancellation and the
connection under the same lock. A request cancelled before the connection
arrives starts no I/O; cancellation during I/O takes the connection and
disconnects it away from the UI thread. Cancellation and completion each
take the connection at most once, and every completed worker removes its
record before posting the answer. A cancellation after that finds nothing,
including while the answer still waits on the UI thread.

The Swift callback's ticket remains until the UI answer arrives
(`AndroidNetworkToolkit`): it owns the answer, not a native request still running.
The common act performer decides whether that answer still has a caller.

The method goes to `HttpURLConnection.setRequestMethod` as written. Android's
implementation takes OPTIONS, GET, HEAD, POST, PUT, DELETE, TRACE and PATCH
and refuses any other token ("Expected one of [...] but was ReadRecord"),
which fails the request with that reason: `sendRequest` stands ☑️ in the
register with what is missing.

## The clipboard

The clipboard is the `ClipboardManager`'s primary clip: words are written as
plain text in place of what it held, and read as the first item's text, none
where it holds no clip.

## Sharing

What the user shares is Android's chooser: the words, then the address on a
line of its own, sent as plain text. The chooser tells which target the user picked
and nothing of a cancel, so the answer comes once the activity is back in
front. A reported choice gives `.targetSelected`, otherwise `.unconfirmed`.

## Files

A file dialog is the system's document picker, started for its result over
the activity and waiting its turn among the questions
([files](../../host/runtime.md#files)); the activity hands its result to the
relay by the request's code, and the picker answers under its ticket. One
that opens asks for the MIME types of every kind's extensions -
`application/octet-stream` for one with no known type, any document where it
names no kind - and several only where asked; one that saves suggests
the act's name and the type of its extension, and the contents are written
to the document the user made, beside the UI thread, before it is answered.
A document's address is its `content:` URI and its name the one its provider
shows; the leave to read it lasts while the application runs. A document is
read beside the UI thread; every answer comes back on it.

A chosen document's new contents are written through its provider's stream
opened to truncate (`"wt"`), beside the UI thread: the provider offers no
whole replacement, so a failure after the stream opened is `outcomeUnknown`.
Before it opens, a refusal - the provider's denial, or "not found", which a
file's document says as its permission denies - is `readOnly` where the
document's stream for reading still opens, and `accessLost` where nothing
opens: a grant revoked or never given.

A document is launched by a view intent with leave to read it, an address by
a view intent of its own; each answers whether an application took it. A
test holds the picker and the launches back in the relay, which records
them.

## The application's own acts

An act no control of the library's stands behind - one the application's
contract declares - is performed by what the application registered for it
(`StateUIActs`, the host layer's `RegisteredActs`), handed the values its
contract declares and answered with those it returns, once the performer
returns; an act nothing registered is refused by its name. An event the
application raises (`StateUIEvents`) reaches every listener to it. Both are
said as the library loads: `JNI_OnLoad` runs on the UI thread and says them
before `AndroidHost.load(_:)`, which registers the host's natives; the
activity starts the host after it.

## The application's own controls

An element of the application's own is realized by a control the
application registered (`StateUIControls`): an object holding an Android view
of the application's own Java, made from Swift through the host's JNI - the
same `Java` calls the host makes, published for this - with the activity.
The host wraps the view as one of its own (`AndroidHostedView`) and places,
measures and shows it as it does every view; the control's registration puts
each member on it. The view tells its Swift half what the user did through
the application's own native methods, by a number the control gave it, so
nothing of the host's numbering or listeners reaches the application.

## Kept values

A kept state's key is in the platform's preferences, as the words its kind
reads back. The host gives the core a reader of them as it starts, through
the application's context - the reader lasts as long as the process, and an
activity does not - and a key is read as its first state is made; a key's
new value is written as its save arrives.

Android restores no windows, so the application's scenes are kept beside the
values, under a key of the host's own, by the host layer's rule ([kept
scenes](../../host/runtime.md#kept-scenes)), and come back at the next
start.

## The clipboard

Android hands the clipboard to the window holding input focus alone, from
Android 10: any other gets nothing from `getPrimaryClip()`, as an empty
clipboard does. The host asks whether the activity's window has the focus
before it reads, and where it has not the read fails with that reason -
`clipboard.read()` throws - rather than saying the clipboard is empty, which
would be a lie an application acts on. A read from a handler of the user's
press stands in the window the user pressed, which has the focus.
