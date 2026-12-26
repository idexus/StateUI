# Scenes

An application's body declares its scenes, each standing at most once: it opens
with its first window and ends with its last. Which scenes stand and which
windows each has open is the library's to hold, never the author's: launch, the
platform and `ApplicationSession.openWindow` open windows, and the user and a
session close them. `OpenScenes` (OpenScenes.swift) keeps the scenes standing as
state the root of the tree reads.

## The scene tree

```text
  Application
    Scene scene<RS>1       one per scene standing, in the order they opened
      Window window<RS>1   a window of the group with no name: "window", and its number
      Window fonts<RS>2    a window of a kind: the kind, and its number
    Scene scene<RS>2
      Window about<RS>1
```

The application is the root and its scenes an arranged list. The host opens
and closes platform windows to match, so a window that leaves the tree is a
window that closes.

A scene's number is the library's - "1", "2", in the order they opened - and
never the platform's, which keeps the patch the same on every run; it is the
scene's name in an act and in what a host keeps. A window's key is its kind
and a number of its own in its scene, in the order its windows opened, which
keeps it the same window when the value it stands for changes. In the tree
both stand behind the record separator (`StructuralKey`, RS above): `scene<RS>1`,
`window<RS>1`, `fonts<RS>2` - keys no author's `.id()` equals, so a view
named `1` beside scene 1 is found as itself by whoever searches from the
root, and the differ reads a scene's number out of its key (`record(key:)`).

The list of scenes is a `@State` the root reads, so a scene opening or ending
builds the application again and nothing in the scenes that stay. Each scene's
record holds its windows as a `@State` its own node reads, so opening a window
in one scene builds nothing of another - and nothing of the windows standing
in it: a window's placeholder is carried while what it was given is the same.

Each scene standing is a `SceneElement`, a composed view whose type is the
scene's own, so its `@State` is paired across renders under its number and
shared by every window of it.

## A scene stands once

A scene stands at most once: a window of it opens in it where it stands, and
opens it where it does not. Every window of a scene shares the scene's state;
what belongs to one window is the `@State` of the view it shows. A scene ends
when its last window goes - the user closed it, a session closed it, or the
scene's session closed them all - and its state goes with it: the next window of
it opens a fresh scene.

What each scene declares is read from the application's body in a read scope
of its own whose reads are dropped, so a write to a scene's state builds that
scene, never the application's root. What a scene declares is therefore fixed:
what a window shows may change, which windows a scene declares may not.

A window of a kind belongs to the scene declaring that kind; one kind is
declared by one scene, and the group with no name by one scene of the
application. Where several declare one, the first does.

## Launch and New

Launch opens one window: of the `WindowGroup` with no name, in the scene
declaring it - else the first window of no value the first scene declares. The
application is made at its first need, so the scene launch opens is settled
then, before anything reads it. *File ▸ New Window* and `openWindow()` open one
more window of that group.

## Opening windows

`ApplicationSession.openWindow` opens a window by its kind, in the scene that
declares it: a `Window(.kind)` once, a window of a `WindowGroup(.kind) { $value in … }`
once a value, and one more window of a `WindowGroup` each time it is asked.
Opening checks the kind is declared and the value's type matches. Whether a
window may open beside another is the platform's: a desktop and an iPad do; a
phone, another tablet and a page in a browser do not; a host that has not
said - a test - does.

A window's kind, its value's text, whether it hides while another scene is in
front and whether it floats are written on every build, either way, so none of
them is ever cleared off a window it was on - those members have no host
default (contracts.md). A window of the group with no name carries no kind.

## A close that is asked

A page, and an arrangement standing where a page stands, answers whether the
window it stands in may close: `.onWindowCloseRequested { … -> Bool }`, said of
the page as its title is. The answer is an ordinary handler under the event
`windowCloseRequested`, so it leaves with its element and a host reads from
the tree that a window is asked.

The asking belongs to the core, one per open window:

- **Who asks.** `WindowSession.close()`, `SceneSession.close()`,
  `ApplicationSession.closeWindow`, and the user's request, which a host
  raises as the window's `closeRequested` once it has kept the window open.
  All come to `OpenScene.close(_:)`.
- **One question.** While the pages of a window answer, its key holds the
  answer's task in `closeQuestions`; a request made meanwhile waits for that
  task and asks nothing. The task clears its own entry.
- **Who is asked.** Every element of the window that hears
  `windowCloseRequested` on the visible path, starting with the top sheet,
  and each one's answers one after another in the order written; the first
  that refuses ends the asking. A window in no render yet, or with
  nothing asked, closes at once, in the caller's own step, as it did before
  the question existed.
- **What counts as consent.** Each handler answering `true`. A handler
  that threw, a run superseded - its page left, or is no longer asked - gives
  no answer, and no answer keeps the window: what the window shows now was not
  asked. Nor does an answer count that was given as its view's answers came or
  went: they are known by their places, so one withdrawn while it is awaited
  would agree for the one that takes its place. An answer that takes its own
  view away as it agrees stands: nothing there is left unasked.
- **All or none.** Several windows - a group, a scene - are asked in the order
  they opened and taken out in one write once all agreed; one refusal throws
  `WindowError.closeRefused` and closes nothing.
- **Outside every run.** The asking and the removal run in a task of no
  handler's run. A requester whose run is superseded while the pages answer -
  its button left - neither stops the question nor loses the close.
- **Its own answer.** A close asked from inside the answer it would wait for -
  directly, or through a question asked within it (`CloseQuestion.asker`) - is
  refused with a complaint; answering `true` is how a page closes its window.
  A question is over once its handler's run ended: a task the answer started -
  refuse now, save, then close - still reads the question and is held by it
  no longer.
- **A window gone meanwhile.** The user closed it where nothing can be asked
  first, or its scene ended: the waiters return, the window being closed as
  they asked, and the late answer closes nothing.
- **An empty payload.** The asking starts the handlers with nothing in the
  event buffer: what the last event left there is not its payload.

The library's own window - the inspector's - is closed unasked
(`closeUnasked`): no page of the application stands in it.

What is not asked: a window the platform closes with no way to keep it - a
scene swiped away, a browser's tab - and the application quitting.

## What the platform hands over

A window the platform made comes through one entry,
`HostBoundary.connectWindow`:

- the platform's first window is the one launch opened;
- a new window of no kind is one more of the group with no name;
- a window the platform kept comes as the kind and the value's text it carried,
  with its scene's kept values, and opens in the scene declaring that kind,
  which opens with it where it does not stand.

A kept window of another kind coming first takes the place of the window
launch opens: what the platform kept is what stands. A kind no scene declares,
or a text that no longer reads as the group's value, is refused, and the host
closes the window; the window launch opens waits on for the platform's next. What the platform kept for a scene lands only where the
scene opens with that window, before its first build; a scene standing already
keeps its own.

## What the platform keeps

For each window the host writes down its kind and its value as text, and with
it the values of its scene's `@State(sceneKey:)`. What comes back at launch is
what the system restores; nothing of the library's decides it.

A window's value is any `Codable` the author chose, and the platform keeps text,
so `JSONText` writes a value as JSON and reads it back - by hand, with no
Foundation, and with an object's members by their keys, so one value is one text
on every run: a dictionary hands its members over in its hash's order. A set,
and a dictionary keyed by other than words or whole numbers - which writes its
pairs as a list - hand theirs over in that order too; each element is written
apart and the list is sorted by the elements' text (the key's, for a pair).
It reads only what JSON writes - a number in JSON's grammar, words with no raw
control - and a number its type cannot hold, which `write` refuses, reads as
nothing, so a value read back can always be written again. Text nested past
256 lists and objects reads as nothing: a reader recursing as deep as text
anyone writes - a link - would run out of stack first.

## A window for a value

`WindowGroup(.kind) { $value in … }` hands its view a `Binding` to a `State` of
the window's own, made when its page is first built and kept with its
`WindowSession`. The state's keep hook retargets the window - its value and the
text the platform keeps - so a write lands the same way whoever makes it: the
view, a control the binding is handed to, the host. The scene reads what it has
open and builds the window again; its key stays, so it is the same window about
another value. A value another window of the kind is open for is refused on the
same roads, before it lands (the storage's `refuses`, asked by `admits` on
every road, state.md) - a write, a post, a movement, a landing, the host's
report of what the user typed or stepped, which is put back: a kind has one
window per value whoever writes, as `openWindow` refuses it, and a binding's
write cannot throw, so the refusal is said once and the window stays about its
own value, written down as it was - the state, the window's record, the
text the platform keeps and the control carrying the value never part.

## Sessions

Each scene has a `SceneSession` in the environment of everything under it, and
each window a `WindowSession`, held by its scene's record for as long as the
window is open, so what a window was told about itself outlives the renders that
describe it.

## Scene keys

A scene record keeps the storage for each of its keys - one key, one piece of
state, in a scene as in the application - what the platform kept for them, and
the keys written since the host last took them. A scene key's write lands on
the UI thread, as every state's does, so the three tables need no lock. What
the platform kept lands before the
scene's first build. The waiting values go out as one act per key per take, scene
by scene in the order they opened (state.md).
