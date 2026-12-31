# Applications and sessions

An application declares its scenes, a scene its windows, and a window shows a
view. While it runs, each of them has a session: an object a view reads and
writes, to open a window, to name it, to hear that it left the screen.

| You want | Write |
| --- | --- |
| one kind of window, sharing nothing | [`WindowGroup { … }`](../controls/Application.md) in the application's body |
| windows that share a library, a document | [a `Scene`](#scenes) around them |
| one more window beside: an inspector, a list of fonts | `Window(.kind)` in [the scene it serves](#window-policy) |
| a window for each document | [`WindowGroup(.kind) { $id in … }`](#a-window-for-a-value) |
| a window opened or closed from code | [`application.openWindow(.kind)`, `window.close()`](#opening-and-closing) |
| a question before unsaved work is lost | [`.onWindowCloseRequested`](#asking-before-a-window-closes) |
| to save as the user leaves | [`window.phase`](#phases) |
| the user back where they were at the next launch | [what is kept](#restoration) |
| a link that opens the application at a page | [`.onLinkOpened`](#links-into-the-application) |
| styles, motion or a theme before the first view | the [application's `init`](../controls/Application.md) |

## Declarations and sessions

```text
you declare                     while it runs             a view reads it as
Application                     ApplicationSession        @Environment(\.application)
└── Scene                       └── SceneSession          @Environment(\.scene)
    └── WindowGroup, Window         └── WindowSession     @Environment(\.window)
        └── a view                      a page has no session: its view says what it is
```

A session's properties are state: a body that reads one is built again when it
changes, and a handler writes to one as to any state. A view always reads the
session of the window it is in.

What the application's session holds:

| Member | Is |
| --- | --- |
| `info` | the application's name, version and build, the theme and the accent in force ([every fact](../concepts/environment.md#what-the-library-offers)) |
| `phase` | whether the application is in use, in sight or out of sight ([phases](#phases)) |
| `scenes` | the scenes open now, in opening order |
| `theme` | nil follows the user's setting, `.light` and `.dark` hold the application in one |
| `accentColor` | the application's own accent, where the user chose none for the system ([theme values](styles-and-drawing.md#theme-values)) |
| `styles` | the [style sheet](styles-and-drawing.md#style-sheets) of every control |
| `motionLaw` | how a change animates where nothing else says ([motion laws](../concepts/motion-and-channels.md#motion-laws)) |
| `openWindow`, `closeWindow` | [opening and closing](#opening-and-closing) |
| `launch(_:)`, `clipboard`, `send(_:)` | [an address opened, the clipboard, a request to a server](asking-the-platform.md) |
| `announce(_:)` | [words for a screen reader](accessibility.md#saying-what-changed) |
| `clock` | [the time and the time zones](../concepts/dates-and-time.md#host-clock-and-time-zones) |
| `call`, `tell` | [an act of your own on the platform](extending.md#host-extension-actions) |

A scene's session holds its `phase`, its `windows` and `close()`. A window's
holds its name, place, size and ground ([Window](../controls/Window.md)), and
what is asked over it: [questions, files and sharing](asking-the-platform.md).

Each platform's own program registers the application and starts it
([Getting started](../getting-started.md)).

## Scenes

A scene is a set of windows and the state they share.
[Scene](../controls/Scene.md) shows the ways to declare a window and whose state
is whose. Which scene a window belongs in follows from what it shares:

```swift
extension WindowKind where Value == Void {
    static let inspector = WindowKind("notes.inspector")
    static let about = WindowKind("notes.about")
}

final class Library {
    @State var selected = "Groceries"
}

final class Account {
    @State var name = "Anna"
}

struct NotesApp: Application {
    @State private var account = Account()

    var body: some Scene {
        NotesScene()
            .environment(account)
        Window(.about) { AboutPage() }
            .environment(account)
    }
}

struct NotesScene: Scene {
    @State private var library = Library()

    var body: some Scene {
        WindowGroup { NotesPage() }
            .environment(library)
        Window(.inspector) { InspectorPage() }
            .environment(library)
            .hidesWhenInactive(true)
            .floatsOnTop(true)
    }
}

struct NotesPage: View {
    @Environment(\.application) private var application
    @Environment private var library: Library
    @Environment private var account: Account

    var body: some View {
        VStack {
            Text("\(account.name)'s notes: \(library.selected)")
            Button("Choose Trip") { library.selected = "Trip" }
            Button("Inspector", policy: .ignoreWhileRunning) {
                try await application.openWindow(.inspector)
            }
            Button("About", policy: .ignoreWhileRunning) {
                try await application.openWindow(.about)
            }
        }
        .spacing(8)
    }
}

struct InspectorPage: View {
    @Environment private var library: Library

    var body: some View { Text("About \(library.selected)") }
}

struct AboutPage: View {
    @Environment private var account: Account

    var body: some View { Text("Notes, for \(account.name)") }
}
```

- The inspector reads what the notes window chose, so both are in one scene
  and share its `Library`.
- About shares nothing with them. Written in the application's body, it is a
  scene of its own.
- What every scene shares, `Account`, belongs to the application, and reaches a
  scene by `.environment(_:)` where the body names it.
- No window is the main one. A scene opens with its first window and ends with
  its last, and its state ends with it. There is at most one of it.
- What a window shows may change; which windows a scene declares may not.

Launch opens a window of the `WindowGroup` with no kind, one in the application.
Without one, it opens the first window of the first scene that needs no value.

A `WindowKind`'s name is written down with every window the platform keeps, so
give it one of the application's own and do not change it between versions.

### A window for a value

`WindowGroup(.note) { $number in … }` makes one window for each value, and the
value is what the platform restores the window by, so it is `Codable`,
`Hashable` and one your store finds the document by at the next launch
([Restoration](#restoration)). The compiler holds the two apart: a kind with a value opens only by
`application.openWindow(.note, value: 7)`, a `WindowKind<Void>` only with none.

The closure is handed a binding. Writing it makes the same window about another
value: `number += 1` turns the window to the next note, with everything else in
it kept. A value another window of the kind is open for is refused, and the log
says so.

### Window policy

Two words say how a window behaves beside the application's others. Both are false
unless said, and a changed value reaches the windows already open:

| | Does | On |
| --- | --- | --- |
| `.hidesWhenInactive(true)` | hides the window while another *scene* is in front, and shows it again with its own | Mac, Windows, GNOME |
| `.floatsOnTop(true)` | keeps it above the application's other windows while the application is in front | Mac, Windows |

A tool window belongs in the scene it serves. In a scene of its own,
`.hidesWhenInactive(true)` hides it exactly when a document is in front. A
window hidden so is not closed: it keeps everything in it, and its phase is
`.background`.

## Opening and closing

The application opens a window by its kind, in the scene declaring it. A session
closes the window or the scene it is of. On a phone there is one window, so say
what stands in for the second:

```swift
extension WindowKind where Value == Int {
    static let note = WindowKind("notes.note")
}

struct NoteButton: View {
    let number: Int
    @Environment(\.application) private var application
    @State private var inSheet = false
    @State private var status = ""

    var body: some View {
        VStack {
            Button("Open note \(number)", policy: .ignoreWhileRunning) { await openNote() }
            Text(status)
        }
        .sheet(isPresented: $inSheet) {
            Text("Note \(number)").padding(24)
        }
    }

    private func openNote() async {
        do {
            try await application.openWindow(.note, value: number)
        } catch WindowError.unsupported {
            inSheet = true
        } catch WindowError.alreadyOpen {
            status = "It is open already"
        } catch {
            status = "\(error)"
        }
    }
}
```

An error nobody catches is only written to the log, and the button seems to do
nothing.

| Call | Does |
| --- | --- |
| `application.openWindow()` | one more window of the group with no kind, as *File ▸ New Window* |
| `application.openWindow(.kind)`, `openWindow(.kind, value: id)` | a window of a kind; its scene opens with it where it is not open |
| `application.closeWindow(.kind)`, `closeWindow(.kind, value: id)` | closes every window of the kind, or the one for the value |
| `window.close()` | closes this window, and its scene with the last; an iPhone always shows one, so a new window follows, as at launch |
| `scene.close()` | closes every window of the scene |

| `WindowError` | Thrown when |
| --- | --- |
| `.unsupported` | the platform opens no second window: a phone, an Android tablet, a browser; `scene.close()` throws it there too |
| `.alreadyOpen` | the one window of a `Window`, or the window for that value, is open |
| `.notOpen` | there is nothing to close |
| `.closeRefused` | a page [asked](#asking-before-a-window-closes) kept its window open: nothing closed |
| `.undeclared` | no scene declares the kind |
| `.wrongValue` | two kinds share a name and differ in their value: give each its own name |
| `.noScene` | the session is of a scene that has ended |

### Asking before a window closes

A page answers whether its window may close, with `.onWindowCloseRequested`: true
closes it, false keeps it open with everything in it. [Window](../controls/Window.md)
shows the ordinary question, "Discard the changes?". It is said of the page, on
[the view a page shows or on an arrangement](navigation-and-presentation.md#what-a-view-says-of-its-page).

Every way of closing asks the same pages:

| Who closes | What a refusal is |
| --- | --- |
| the user: the close button, the system's Back at the first page on Android | the window stays |
| `window.close()` | it throws `WindowError.closeRefused` |
| `scene.close()`, `application.closeWindow(_:)` | the same, and none of the windows closes |

- **Only pages in sight are asked:** the top sheet first, then the page shown,
  then the arrangements around it. The first refusal ends the asking. A page
  beneath another or in another tab has no vote: ask on the arrangement for
  what must be asked whichever page shows.
- **One question at a time.** Closing again while the user is reading it waits
  for the same answer.
- **No answer keeps the window.** So does a handler that throws.
- **A page does not close its window from inside its answer:** that call is
  refused, and answering true is how it closes.

To save before closing, await the save in the answer itself, and answer by what
you sent: words the user typed while it was on its way are still unsaved, so the
window stays. A save that throws keeps it open too.

```swift
struct SavingPage: View {
    @Binding var text: String
    @Binding var saved: String
    let write: @MainActor (String) async throws -> Void

    var body: some View {
        TextEditor($text)
            .onWindowCloseRequested {
                let snapshot = text
                guard snapshot != saved else { return true }
                try await write(snapshot)
                saved = snapshot
                return text == snapshot
            }
    }
}
```

An iPad's window swiped away, a browser's tab, an Android task removed and the
application quitting ask nobody: keep what must survive them as it changes
([Restoration](#restoration)). A test asks as the user does with
[`requestClose()`](testing.md#closing-a-window).

## Phases

The application, a scene and a window each have a `SessionPhase`:

| | Application | Scene | Window |
| --- | --- | --- | --- |
| `.active` | one of its windows is in use | one of its windows is in use | it is in use |
| `.inactive` | in sight, another application is in front | in sight, another scene is in front | in sight, another window is in front |
| `.background` | nothing of it is in sight | none of its windows is in sight | minimized, hidden, not made yet, or going away |

The life of a scene and its windows:

| What happens | Window | Scene | Application |
| --- | --- | --- | --- |
| it opens | `.background`, `.inactive`, then `.active` | begins `.active` | `.active` |
| another window of the scene comes to the front | `.inactive` | `.active` | `.active` |
| a window of another scene does | `.inactive` | `.inactive` | `.active` |
| another application does | `.inactive` | `.inactive` | `.inactive` |
| it is minimized, or the user leaves the application on a phone | `.background` | `.background` once none of its windows is in sight | `.background` once none of its windows is in sight |
| it closes | `.background`, and its state ends | ends with its last window, and its state with it | goes on |

With its last window closed, an application on Windows and GNOME ends. On a Mac
it goes on, and a click in the Dock opens a new window. In a browser the page
stands empty, and loading it again or a link into the application opens one.

Save as a window goes to the background: nothing promises that the process comes
back. `.onChanged(window.phase, policy: .waitForPrevious) { _, phase in … }` hears
each phase in turn, and waits for a save under way. A page covered by another in
its window is no phase of the window's:
[`.onDisappearing`](navigation-and-presentation.md#coming-and-going) hears that.

## Links into the application

A link of the application's own scheme, chosen in a mail or a browser, opens the
application or comes to it where it runs. The page says what to do with it, and
an address usually becomes a path:

```swift
enum Route: Hashable {
    case note(Int)

    /// The route a link names: `notes://note/7`.
    static func route(for address: String) -> Route? {
        guard let number = address.split(separator: "/").last.flatMap({ Int($0) }) else { return nil }
        return .note(number)
    }
}

struct NotesPage: View {
    @State private var path: [Route] = []

    var body: some View {
        NavigationStack($path) {
            Text("Notes").pageTitle("Notes")
        } destination: { route in
            Text("\(route)").pageTitle("Note")
        }
        .onLinkOpened { address in
            if let route = Route.route(for: address) { path = [route] }
        }
    }
}
```

The link reaches one window: the one the platform names, else the one the user
was in last, else the first, of those where a page hears links. Every page and
arrangement of it that hears links hears it, the outermost first. One that comes
before any window waits for it. A handler that awaits - a sign-in finished in the
browser - takes a policy, `.onLinkOpened(policy: .waitForPrevious) { … }`. To show
a link in a window of its own, open one for its value.

Each platform registers the scheme in the application's own folder for it:

| Platform | Where |
| --- | --- |
| Mac, iPhone, iPad | `CFBundleURLTypes` in `Info.plist` |
| Android | an `ACTION_VIEW` intent filter on the activity in `AndroidManifest.xml`, its launch mode `singleTask` |
| Windows | `WinUIHost.run(linkSchemes: ["notes"])` in `main.swift` |
| GNOME | a line in `Platforms/GTK/link-schemes` |
| Web | nothing: a link is the page's address with a fragment, `#note/7` |

Where a sign-in library asks for your own delegate or activity, subclass
`UIKitApplicationDelegate` and start with
`UIKitHost.run(delegate: AppDelegate.self)`; on Android subclass
`StateUIActivity`, calling `super` in what you override.

## Restoration

A host can open the application's windows again at the next launch, each as its
kind and for its value, in the scene declaring it. On a Mac the system decides
which come back; Windows and GNOME keep the last scenes that had a window. Give
the application a window that opens without a document too, such as a chooser:
launch uses the `WindowGroup` with no kind. What else comes back is what you
keep:

| To bring back | Keep it in |
| --- | --- |
| which windows were open, and for which values | nothing to write |
| what one window is about | its value, `$id` in `WindowGroup(.kind) { $id in … }` |
| what all windows of a scene share: a section, a panel's size | [`@State(sceneKey:)`](../concepts/state-and-reactivity.md#state-kept-with-a-scene) |
| a setting of the whole application | [`@State(persistentKey:)`](../concepts/state-and-reactivity.md#persistent-state) |
| the user's documents | a file or a server of your own |

A scene's key holds one value for the scene, so two windows of one
`WindowGroup` share it: what belongs to one of them goes into its value. Kept
values are there before the scene's first view is built.

A window whose kind the application no longer declares, or whose value no longer
reads as the kind's type, does not come back.

**A document's window comes back by its value, not with its file.** Make the
value an identifier your own store keeps: an index names another document once
the list is reordered, and two files may have one name. Look the identifier up as
the window is built; where the document is gone, say so and offer to find it
again. A [`ChosenFile`](asking-the-platform.md#update-a-selected-document) is
access for this run alone. Unsaved words are yours to keep apart.
