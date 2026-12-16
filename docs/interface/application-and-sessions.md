# Applications and sessions

StateUI separates structural declarations from the identity-bearing objects
that exist while an application runs:

```text
declaration                     runtime state
-----------                     ------------------
Application                     ApplicationSession
Scene                           SceneSession
WindowGroup, Window             WindowSession
```

A declaration answers what it is composed of. Its session answers what the
particular running instance is called, where it stands in its lifecycle, and
what actions can be taken on it. Sessions are ordinary objects with `@State`
properties, read by name: `@Environment(\.application)`, `\.scene`,
`\.window`. The page a view stands on
has no session: what it is, its view says by modifier
([What a view says of its page](#what-a-view-says-of-its-page)).

## Application

An application's `body` lists its scenes. Where its windows share nothing,
that is a `WindowGroup` showing a view: launch opens one window of it, and
*File ▸ New Window* one more.

```swift
struct SingleWindowApp: Application {
    var body: some Scene {
        WindowGroup { HomePage() }
    }
}

struct HomePage: View {
    var body: some View { Text("Home") }
}
```

`Application` is a protocol with one property, `var body: some Scene`. The body
lists scenes: a type of the application's own conforming to `Scene`, or a
`WindowGroup` or `Window` written there, which is a scene of its own. A view
written there does not compile, because a view stands in a window. The
application is made once, at its first need, and kept for the life of the
process, so a `@State` it declares outlives every window; what every scene
shares belongs to it, offered to a scene with `.environment(_:)` on the
scene ([Scenes](#scenes)).

`ApplicationSession` owns process-wide policy and reports process-wide state:

| Member | Meaning |
| --- | --- |
| `phase` | active, inactive, or background |
| `info` | what the host says the application is, an `ApplicationInfo`: `name`, `packageName`, `version`, `build`, `libraryVersion`, the StateUI release it runs on, `theme`, the theme in force, and `accentColor`, the accent the user chose for the system, both kept current as the user switches them ([What the library offers](../concepts/environment.md#what-the-library-offers)) |
| `theme` | the theme the application holds: nil follows the user, `.light` and `.dark` hold it ([The application's theme](#the-applications-theme)) |
| `scenes` | the scenes standing, in opening order |
| `styles` | the application's `StyleSheet` |
| `motionLaw` | the application's motion law: how a change animates where nothing else says ([Motion and channels](../concepts/motion-and-channels.md)) |
| `openWindow()` | opens one more window of the `WindowGroup` with no name, as *File ▸ New Window* does |
| `openWindow(_:)`, `openWindow(_:value:)` | opens a window of a kind, in the scene declaring it |
| `closeWindow(_:)`, `closeWindow(_:value:)` | closes every window of a kind, or the one for a value |

### The application's theme

An application follows the theme the user chose until it holds one of its
own. `application.theme` is nil until it is written; `.light` or
`.dark` shows every window in that theme with each platform's own call, and
nil gives it back to the user's setting. It is a state, so a control takes it
whole: `Picker([nil, .light, .dark], selection: application.$theme)`.
`info.theme` reports the theme in force - always light or dark - which
every `Color(light:dark:)` resolves against.

```swift
@Environment(\.application) private var application

Button("Dark") { application.theme = .dark }
Button("As the system") { application.theme = nil }
```

`info.accentColor` is the accent the user chose for the system - on a
platform with none, the application's own tint - reported live, so a view
reading it is built again when the user changes it.

```swift
@Environment(\.application) private var app
@State private var on = false

Toggle($on).tint(app.info.accentColor)
```

Configuration needed before the first view is built belongs in the
application's initializer:

```swift
@MainActor
enum AppStyles {
    static var sheet: StyleSheet {
        StyleSheet {
            Style<Text>().font(.size(15))
        }
    }
}

struct NotesScene: Scene {
    var body: some Scene { WindowGroup { Text("Notes") } }
}

struct NotesApp: Application {
    @Environment(\.application) private var application

    init() {
        application.styles = AppStyles.sheet
        application.motionLaw = .spring(response: .milliseconds(300))
    }

    var body: some Scene { NotesScene() }
}
```

## Scenes

A scene is a set of windows and the state they share. Each scene the
application declares stands at most once: it opens with its first window and
ends with its last, and its state goes with it.

`Scene` is a protocol with one property, `var body: some Scene`, which lists
the scene's windows in any number and order; a view or another scene written
there does not compile. No window is a main one: the window launch opens is
one window of the `WindowGroup` with no name, like any other, and closing it
closes that window alone.

```swift
extension WindowKind where Value == Void {
    static let inspector = WindowKind("notes.inspector")
}

extension WindowKind where Value == Int {
    static let document = WindowKind("notes.document")
}

final class Library {
    @State var titles: [String] = []
}

struct NotesPage: View { var body: some View { Text("Notes") } }
struct InspectorPage: View { var body: some View { Text("Inspector") } }

struct DocumentPage: View {
    let number: Int
    var body: some View { Text("Document \(number)") }
}

struct NotesScene: Scene {
    @State private var library = Library()

    var body: some Scene {
        WindowGroup { NotesPage() }
            .environment(library)
        Window(.inspector) { InspectorPage() }
            .environment(library)
        WindowGroup(.document) { $number in
            DocumentPage(number: number)
        }
    }
}
```

A scene declares its windows three ways:

- `WindowGroup { ... }` with no name - one in the application - is the window
  launch opens, and *File ▸ New Window* makes one more of it;
- `WindowGroup(.kind) { ... }` makes as many windows of the kind as are
  opened, and `Window(.kind) { ... }` makes one;
- `WindowGroup(.kind) { $id in ... }` of a kind with a value - a
  `WindowKind<ID>` - makes one window per value. The value is `Codable` and
  `Hashable` so it can identify and restore the window, and the closure
  receives a `Binding`, so the same window can be retargeted without replacing
  its session; a value another window of the kind is open for is refused and
  said once, as `openWindow` refuses it - one window per value, whoever
  writes: a handler, a post, a movement through the binding's channel,
  or the control the host reports into, which is put back to the window's
  value. A kind with a value opens only with a value of its type,
  `application.openWindow(.kind, value: id)`, and a kind of no value -
  `WindowKind<Void>` - only without one: the compiler refuses the other.

Every window of a scene shares the scene's `@State`. What belongs to one
window is the `@State` of the view it shows: two windows of `NotesPage` each
keep a place of their own, and both read the scene's `library`. An object
reaches the views of a window by `.environment(_:)` on its `WindowGroup` or
`Window`, and every window of a scene by `.environment(_:)` on the scene where
the application's body names it; a nearer one of the same type overrides it
for its own branch. What a window shows may change; which windows a scene
declares may not.

A window belongs to the scene declaring its kind. A window that belongs to
none of the others - About, the preferences - is a scene of its own:

```swift
import StateUI

extension WindowKind where Value == Void {
    static let editor = WindowKind("notes.editor")
    static let about = WindowKind("notes.about")
}

struct NotesApp: Application {
    var body: some Scene {
        WindowGroup { NotesPage() }
        EditorScene()
        AboutScene()
    }
}

struct EditorScene: Scene {
    var body: some Scene {
        WindowGroup(.editor) { EditorPage() }
    }
}

struct AboutScene: Scene {
    var body: some Scene {
        Window(.about) { Text("Notes 1.0") }
    }
}

struct NotesPage: View {
    @Environment(\.application) private var application

    var body: some View {
        VStack {
            Button("New editor", policy: .ignoreWhileRunning) { try await application.openWindow(.editor) }
            Button("About", policy: .ignoreWhileRunning) { try await application.openWindow(.about) }
        }
    }
}

struct EditorPage: View {
    @Environment(\.window) private var window
    @Environment(\.scene) private var scene

    var body: some View {
        VStack {
            Button("Close", policy: .ignoreWhileRunning) { try await window.close() }
            Button("Close every editor", policy: .ignoreWhileRunning) { try await scene.close() }
        }
    }
}
```

- A window written in the application's body, like the `WindowGroup` here, is
  a scene of its own with no state.
- `application.openWindow(.editor)` opens one more editor window, in the scene
  declaring `.editor`, which opens with it where it does not stand.
- `application.openWindow(.about)` opens the About window once, and answers
  `WindowError.alreadyOpen` while it is open.
- `window.close()` closes one window, and the scene ends with its last;
  `scene.close()` closes every window of the scene at once.

`WindowKind` names are durable application vocabulary. Use stable,
application-qualified names because restoration records them.

Every window carries the same four host metadata values. `windowKind` is its
kind - none for a window of the `WindowGroup` with no name - and `windowValue`
the encoded per-value identity where the group has one. `hidesWhenInactive`
and `floatsOnTop` are always explicit booleans, so changing either policy
updates an existing native window without replacing it.

### Window policy

`hidesWhenInactive` and `floatsOnTop` describe how a group's windows stand
beside the application's other scenes:

```swift
extension WindowKind where Value == Void {
    static let inspector = WindowKind("notes.inspector")
}

struct InspectorPage: View { var body: some View { Text("Inspector") } }

struct ToolsScene: Scene {
    var body: some Scene {
        Window(.inspector) { InspectorPage() }
            .hidesWhenInactive(true)
            .floatsOnTop(true)
    }
}
```

Both default to `false` and are independent.

- `hidesWhenInactive(true)` hides each window of the group while another scene
  of the same application is in front, then shows it again with its own scene.
  It does not close the window or end its `WindowSession`.
- `floatsOnTop(true)` keeps the group's windows above the application's other
  windows while the application is in front. It does not make them global
  always-on-top windows.

Changing either policy updates windows that are already open. In particular,
turning `hidesWhenInactive` off while a window is hidden by its scene makes that window
visible again. Window lifecycle reports follow effective visibility: overlapping
scene and application hiding produces one `stopped`, and the window is active
again only after neither cause keeps it hidden.

Both policies are adaptive: a host implements them with its native window
relationships when that platform exposes the capability. A declaration is not
evidence that a particular host implements the policy; the
[platform matrix](../platform-contract.md#contract-members) is the
support authority.

## Application, scene and window phases

`ApplicationSession.phase`, `SceneSession.phase` and `WindowSession.phase` are
one `SessionPhase` at three ownership scopes:

| Phase | Application | Scene | Window |
| --- | --- | --- | --- |
| `.active` | one of the application's windows is in use | one of this scene's windows is in use | the window is in use |
| `.inactive` | application windows remain visible while another application is in front | this scene remains visible while another scene is in front | the window shows behind another |
| `.background` | none of the application's windows can be seen | every window of the scene is out of sight, or the application is hidden | the window is minimized, hidden or going away |

A multi-window application can therefore be `.active` while one of its scenes
is `.inactive`, and a scene `.active` while one of its windows is `.inactive`.
`SceneSession.phase` starts at `.active` when a new scene is being brought up
and then follows reports for that scene. A window starts in `.background`,
before the platform has made it, and is `.inactive` once made until it is the
one in use. Coming back from out of sight is no phase of its own: the window
is active again.

The scene node has four host reports. `activated`, `deactivated`, and
`stopped` move `SceneSession.phase`. `windowClosed` - the user closed one of
the scene's windows - removes the window by the key the host supplies, and the
scene ends with its last. A tree-driven close emits no close report: the Swift
tree already owns that decision.

Lifecycle is an effective state, not a count of native callbacks. If a scene's
only window is minimized and the application is then hidden, showing the
application again makes neither the window nor its scene active. They
advance only after the remaining minimized cause ends. The same rule prevents
duplicate phase changes when callbacks overlap.

## Scene-local restored state

`@State(sceneKey:)` is ordinary state whose storage belongs to the scene
standing: every window of the scene reads the one value. The host keeps it
with the scene's windows and hands it back before the restored scene is
described.

```swift
extension SceneKey where Value == Int {
    static let selectedDocument = SceneKey("com.example.notes.selected-document")
}

final class SelectionModel {
    @State(sceneKey: .selectedDocument) var document = 0
}
```

A scene key keeps any `Codable` value. A scene stands once, so its key holds
one value, which ends with the scene.
Process-wide preferences use `@State(persistentKey:)` instead; see
[State and reactivity](../concepts/state-and-reactivity.md).

## Opening and closing

The application opens a window by its kind; a session closes the exact
window or scene it is:

```swift
extension WindowKind where Value == Void {
    static let inspector = WindowKind("notes.inspector")
}

extension WindowKind where Value == Int {
    static let document = WindowKind("notes.document")
}

struct WindowsPage: View {
    @Environment(\.application) private var application
    @Environment(\.scene) private var scene
    @Environment(\.window) private var window

    var body: some View { Text("Windows") }

    func rearrange() async throws {
        try await application.openWindow()
        try await application.openWindow(.inspector)
        try await application.openWindow(.document, value: 7)
        try await application.closeWindow(.document, value: 7)
        try await window.close()
        try await scene.close()
    }
}
```

A window opens in the scene declaring its kind, which opens with it where it
does not stand. Whether a window may open beside another is the platform's. A
desktop and an iPad open one; a phone, an Android tablet and a page in a
browser answer `.unsupported`.
`SceneSession.windows` and `ApplicationSession.scenes` are reactive readings.
A body that reads either is rebuilt when the collection changes.

Operations fail explicitly with `WindowError`: `.alreadyOpen`, `.notOpen`,
`.noScene`, `.undeclared`, `.wrongValue`, `.unsupported`, or `.closeRefused`.
A retained session does not silently start referring to a newer scene after
its own scene ends.

### Asking before a window closes

A page answers whether its window may close. `.onWindowCloseRequested` is said
of the page, as its title is - on the view a page shows, or on an arrangement
standing where a page stands. `true` closes the window; `false` keeps it open
with everything in it as it stands:

```swift
struct DraftPage: View {
    @Environment(\.window) private var window
    @State private var draft = ""
    @State private var saved = ""

    var body: some View {
        TextEditor($draft)
            .onWindowCloseRequested {
                guard draft != saved else { return true }
                return try await window.confirm(
                    "Discard the changes?", accept: "Discard", cancel: "Keep editing")
            }
    }
}
```

Every way of closing asks the same pages:

| Who asks | How it hears the answer |
|---|---|
| The window's user: its close button, the system's Back at the root on Android | The window stays, or closes |
| `window.close()` | Returns, or throws `WindowError.closeRefused` |
| `scene.close()`, `application.closeWindow(_:)` | All the windows close, or none: `WindowError.closeRefused` |

- **One question.** Requests made while a page answers wait for that answer;
  the page is asked once.
- **Every page of the window.** Each page and arrangement that is asked
  answers, the outermost first, one answer after another; the first refusal
  ends the asking.
- **An answer that never comes keeps the window.** A handler that throws is
  reported as any handler's error, and a page that left the window before it
  answered gave no answer for what the window shows now.
- **A page does not close its own window from inside its answer.** That close
  is refused; answering `true` closes the window. A page that must finish
  something first refuses, and closes the window itself once it is done:

  ```swift
  struct SavingPage: View {
      @Environment(\.window) private var window
      @State private var saved = false

      var body: some View {
          Text(saved ? "Saved" : "Unsaved")
              .onWindowCloseRequested {
                  guard !saved else { return true }
                  Task {
                      try await save()
                      try await window.close()
                  }
                  return false
              }
      }

      private func save() async throws {
          saved = true
      }
  }
  ```

A program's close that a page refuses is caught where the application wants to
say so:

```swift
struct ClosingPage: View {
    @Environment(\.window) private var window
    @State private var status = ""

    var body: some View {
        VStack {
            Button("Close", policy: .ignoreWhileRunning) { await close() }
            Text(status)
        }
        .onWindowCloseRequested { false }
    }

    private func close() async {
        do {
            try await window.close()
        } catch {
            status = "The window stays open"
        }
    }
}
```

What is not asked: a window the platform closes with no way to keep it - an
iPad's scene swiped away, a browser's tab, an Android task removed - and the
application quitting. Keep what must survive those in state the platform
restores ([Scene-local restored state](#scene-local-restored-state)). The
[platform matrix](../platform-contract.md#contract-members) says where the
user's request is asked (`Window.closeRequested`).

In a test, `TestWindow.requestClose()` asks as the user does and answers
whether the window closed.

## Links into the application

A link of the application's own scheme - chosen in a mail, a browser, a
notification - opens the application, or comes to it where it runs, and one of
its windows is given it. The page it stands in hears it - said, as its title is,
on any view the page shows, or on the arrangement where the page stands - and
the handler writes that view's own state:

```swift
import StateUI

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
            Text("Notes")
        } destination: { route in
            Text("\(route)")
        }
        .onLinkOpened { address in
            if let route = Route.route(for: address) { path = [route] }
        }
    }
}
```

The link reaches one window: the one the platform gives it to, where a page of
it hears links, else the one the user was in last, else the first open; every
page and arrangement of it that hears links hears it, the outermost first. A
link that comes before any such window waits for the first. A view reaches its
scene's state by a binding the scene hands it, as it reaches any. A handler that awaits - a sign-in
finished in the browser exchanging its code - takes a policy,
`.onLinkOpened(policy: .waitForPrevious) { address in … }`. A window of a kind for a
value is how a link opens a window of its own:
`try await application.openWindow(.document, value: id)`.

The scheme is the head's to register, in its platform's own file: the Mac's and
iOS's `CFBundleURLTypes`, an Android activity's `ACTION_VIEW` intent filter -
the activity `singleTask`, so a link reaches the running one - a GTK head's
`Platforms/GTK/link-schemes`, which its desktop entry takes, and on Windows
`WinUIHost.run(linkSchemes:)`, which registers them as the application
starts and keeps it one instance. On the Web a link is the page's address
with a fragment, `#note/7`, as the page opens and as its fragment changes.

An application whose SDK asks for its own iOS delegate subclasses
`UIKitApplicationDelegate` and starts with
`UIKitHost.run(delegate: AppDelegate.self)`; on Android its activity
subclasses `StateUIActivity`, calling `super` where it overrides.

## Restoration

Restoration has two inputs with different owners:

- the platform keeps the windows that were open - AppKit and UIKit by their
  own restoration, Android, WinUI and GTK in a store of their own, the Web in
  the browser's storage for the page's site - each with its kind, its value's
  text and its scene's `@State(sceneKey:)` values;
- StateUI brings each back as its kind for its value, in the scene declaring
  it, which opens with it and its kept values where it does not stand.

Restoration never changes the structural contract. A window kind must still be
declared, and its saved value must still decode as the group's declared type.
A record that no longer reads is refused rather than mapped onto another
window.

A restored scene's kept values land before its first build, so every window of
it starts from what the scene kept.

## Window session

`WindowSession` owns one running window's phase, title, geometry requests,
translucency, and `close()` operation. What the window shows - its pages, its
sheets, its bar - is the view its `WindowGroup` or `Window` shows.

| Member | Meaning |
| --- | --- |
| `phase` | the last lifecycle phase reported by the host |
| `title` | the name used by native window chrome and system window surfaces |
| `x`, `y` | optional top-left position of the outer frame, counted from the top-left corner of its screen's work area (the screen less its menu bar, Dock or taskbar) |
| `width`, `height` | optional requested content-area size |
| `minimumWidth`, `minimumHeight` | optional lower content-size bounds |
| `maximumWidth`, `maximumHeight` | optional upper content-size bounds |
| `isMaximizable`, `isMinimizable` | whether the corresponding native operation is permitted |
| `background` | what the window is made of behind its pages: a color, or a blur or glass the desktop shows through, where the platform can show it |
| `close()` | closes this exact window; its scene ends with its last |

Position and size are four independent optional requests:

```swift
@Environment(\.window) private var window

window.x = 120
window.y = 80
window.width = 900
window.height = 640
window.minimumWidth = 560
window.minimumHeight = 420
window.maximumWidth = 1600
window.maximumHeight = 1200
window.isMaximizable = true
window.isMinimizable = true
```

`width` and `height` describe the content area: what the window's title bar
and toolbar leave uncovered. A host whose content reaches under them, as
AppKit's does, sizes the window so that this area has the requested size, and
bounds it the same way. Changing one axis must not reapply a stale value for
another axis. `nil` leaves that axis under native
window ownership, including user resizing and platform restoration. Minimum
and maximum values constrain resizing; equal minimum and maximum values express
a fixed dimension. A minimum wins over a smaller maximum on the same axis.
Where a host realizes a maximum - AppKit and WinUI - it bounds maximizing
too: maximized, a window that has one grows to that size at most, and on a
Mac it takes no full screen, so a window meant to fill a large screen sets
none. Elsewhere the platform sizes the window
([Platform contract](../platform-contract.md)).
Clearing a constraint or operation preference restores the native value the
host found when it adopted the window. Full-screen hosts may retain geometry
requests without presenting movable or resizable window chrome.

`title` names the window where the page on show does not. On every host the
window is named after the page on show while it has a title - an empty one is
none - and after `title` otherwise; where neither says one, the platform's own
name stands (on a Mac, the application's). The window's bar, native window
menus, the system's window switcher, restoration surfaces and accessibility
follow the same name.
The name a window's bar declares for the application never names the window:
it describes only what the chrome shows ([The window's bar](#the-windows-bar)).

`isMaximizable` and `isMinimizable` govern the native operations, not merely
the appearance of one button. A host blocks equivalent native commands while
the corresponding value is `false`. `nil` preserves the platform's existing
capability.

`background` is what the window is made of behind its pages - around a
floating sidebar, under a page that paints no background of its own: a
color, or a blur the desktop shows through, from `.ultraThin`, which lets the
most through, to `.ultraThick`, its tint lying over it. On AppKit the window's
own blur lies under the page, and the margin around a floating sidebar shows
it; on WinUI the desktop acrylic. It is a desktop semantic: a host whose
windows cannot show what is behind them paints the blur's color instead.
Text belongs on a surface of its own rather than straight over the desktop.
`nil` keeps the platform's own window, and so does a nil half of a pair:

```swift
@Environment(\.window) private var window

VStack { … }
    .onCreated {
        window.background = .blur(.thick.tint(Color(hex: 0x512BD4, opacity: 0.15)))
    }
```

```swift
@Environment(\.window) private var window

VStack { … }
    .onCreated {
        // The platform's own window in the light theme, a tinted blur in the dark.
        window.background = Material(light: nil, dark: .blur(.thick.tint(Color(hex: 0x512BD4, opacity: 0.15))))
    }
```

The surfaces laid over the window's pages stand on its background too - a
sheet, and a sidebar sliding over the detail where its sidebar view says no
`sidebarOverlayBackground` - each laid over the platform's own sheet or drawer, so
their words keep an opaque surface under them.

The host reports the window's `phase` through the same session - a
`SessionPhase`, the one the scene's and the application's phases are too:

| Phase | Meaning |
| --- | --- |
| `.active` | the window is in front and receiving input |
| `.inactive` | it is showing, and another window or application is in use - as it is once the platform has made it |
| `.background` | it cannot be seen - minimized, hidden with its scene or its application, or going away, and before the platform has made it; save work here |

The exact path is platform-adaptive: a host reports only transitions that
occur in its lifecycle. Each phase it reports is rendered before its next
report, so `.onChanged(window.phase)` sees every one. A host reports a phase
only when it differs from the last it reported, so a repeated native callback
triggers no extra reaction.

```swift
@Environment(\.window) private var window
func saveDraft() async throws {}

VStack { … }
    .onChanged(window.phase, policy: .waitForPrevious) { oldPhase, newPhase in
        if newPhase == .background {
            try await saveDraft()
        }
    }
```

## What a view says of its page

Whatever a container shows as a screen - a window's view, a navigation stack's
root and destinations, a tab, either half of a sidebar view, a sheet - stands on
a page. Nobody declares one: the container puts the view on a page, kept for
as long as the same view stands there - the same view type under the same
explicit id. Another view in that place stands on a page of its own.

What the page is, the view it shows says by modifier:

| Modifier | Meaning |
| --- | --- |
| `.pageTitle` | navigation title, and the caption where the page is an item of something else |
| `.pageIcon` | the page's representative image: a tab's icon, and a sidebar page's mark where it names the application |
| `.pageBackground` | what the whole page is made of behind what it shows - a color, a gradient, a blur or glass - also where the view does not reach; on an arrangement, what each of its pages that says none stands on |
| `.showsNavigationBar` | whether a containing navigation stack shows its bar for this page |
| `.showsTitle` | whether the page shows its title - on its bar, or over its content where the bar names the application; the title names the window and the way back all the same |
| `.pageTitlePosition` | where the title stands on the bar, a `TitlePosition`: `.start` right after the way back and the sidebar's toggle, the actions at the other edge, on every platform; `.automatic` where the platform stands it - at the bar's start on a desktop and on Android, in its middle on iOS and on the Web |
| `.showsBackButton` | whether that bar offers its native back affordance |
| `.backButtonTitle` | short title supplied by this page for the page pushed above it |

What is not said is left with the host. Each takes a value, and each but
`.pageIcon` a state, `$x`, which the host follows with no view built again. The space between the page's
edge and what it shows is that view's own `.padding`. These are said of the
page only by the view it shows - or by that view's `body` - and a view further
in that says them says nothing, and is told so once.

An arrangement - `NavigationStack`, `TabView`, `SidebarView` - is
a view that stands where a page stands, as the page itself: written there, or
the `body` of the view written there - through a modifier, a `ViewScope`, or
an `if`/`else` whose every branch is one. A `body` whose type cannot tell - an
`if` choosing between an arrangement and another view, an `AnyView` - stands
on a page. Anywhere else - inside a `VStack`, inside a page's content - an
arrangement is left out and said once. It fills where it stands, so
it keeps only what its contract declares, and takes its own `.pageTitle` and
`.pageIcon`, for where it is an item of something else, such as a tab, and
`.pageBackground`, the ground of each of its pages that says none.
In a [sidebar view](navigation-and-presentation.md), put the title and
icon on each pane's page. StateUI reports a title or icon on the
`SidebarView` itself and ignores it.

Apply [`.safeAreaInset`](layout.md#safe-areas-and-clipping) and
[`.identityScope(keeping:)`](layout.md#identity-across-layouts) to the
content of a single page. On a `NavigationStack`, `TabView`, or
`SidebarView`, including a view whose body builds one, StateUI reports
the misplaced modifier and keeps the arrangement in place. Around a
page's content, each stands where the content stood: what the content
says of its page - written before the modifier or in its `body` - stays
the page's, and what is written after the modifier stands over it. The
inset's bar and the views the scope keeps say nothing of the page.

What has a body of its own - the page's actions, the view in its title's place
and its menus - is declared in the view as well, with `.toolbar { }`,
`.titleView { }` and `.menuBar { }`, and built with the state it follows (see
[Navigation and presentation](navigation-and-presentation.md#toolbars)). So is
what the page lays over its window, with `.overlays { }`: declared on a
window's page it stands over every page the window shows, under its sheets;
declared on a page further in it stands while that page is shown
([Over every page](navigation-and-presentation.md#over-every-page)).

The back-button title belongs to the page being returned to, not the page
currently on top. Hiding the native back button hides that affordance; it is
not a cross-platform navigation lock. Title views, toolbar
items, and menu items are ordinary identified subtrees built where their
native surface presents them. A sheet is adaptive: each host uses its
platform's native presentation for the pages views present
([sheets](navigation-and-presentation.md#sheets)).

Page content remains compositional. An image behind content is an `Image` in
the page tree, safe-area participation is a layout property, and input is
released explicitly with a handle's `unfocus()` or `window.hideOnScreenKeyboard()`. A custom title,
including an image, belongs in `.titleView { }`; bar foreground color
belongs to the containing page arrangement.

A value the body computes is said again whenever the body is built again:

```swift
struct EditorPage: View {
    @State private var text = ""
    @State private var dirty = false

    var body: some View {
        TextEditor($text)
            .toolbar {
                Button("Save") { save() }
                    .isEnabled(dirty)
            }
            .pageTitle(dirty ? "Draft - Edited" : "Draft")
    }

    private func save() { dirty = false }
}
```

The page hears its phases through handlers, one per phase, which separate
general visibility from navigation-specific movement:

| Modifier | Runs |
| --- | --- |
| `.onAppearing` | as the page is about to become visible, including a return or tab selection |
| `.onNavigatedTo` | once a navigation move has arrived at it |
| `.onNavigatingFrom` | as a navigation move is about to leave it |
| `.onDisappearing` | as it is covered or left, including a tab selection change |
| `.onNavigatedFrom` | once the navigation move away from it has completed |

A navigation arrival runs `.onAppearing` and then `.onNavigatedTo`. A
navigation departure runs `.onNavigatingFrom`, `.onDisappearing`, and then
`.onNavigatedFrom`; a tab switch needs only disappearance and appearance. A
host does not invent navigation phases for a visibility change that was not a
navigation move, and a page whose view hears no phase is told none.

`onCreated` and `onDestroying` describe the lifetime of a StateUI element;
they are not substitutes for page appearance or window activation. Use the
session phase whose scope matches the work.

## The window's bar

What the bar says, each page says of itself; how the bar looks, the
arrangement around the pages declares - as values read in the body, so both
follow the state they read with no write of their own:

```swift
import StateUI

struct NotesPage: View {
    @State private var showsFolders = true
    @State private var folder = "Personal"
    @State private var query = ""

    var body: some View {
        SidebarView {
            Text("Folders")
                .pageTitle("Notes")
                .pageIcon("notes.png")
        } detail: {
            Text("Notes in \(folder)")
                .pageTitle(folder)
        }
        .showsSidebar($showsFolders)
        .barBackground(.cornflowerBlue)
        .barForegroundColor(.white)
        .titleView {
            SearchField($query)
        }
        .toolbar {
            Button("New folder") { folder = "Untitled" }.placement(.sidebar, at: .start)
            Button("Account") {}
        }
    }
}
```

A page's bar shows its title, and nothing climbs from around the page. `barBackground` - a color, a gradient, a blur or
glass - and `barForegroundColor` make the bar and what stands on it, each taken
from the nearest arrangement
on the visible path that declares it, so a stack further in paints its own bar
while it is shown; a sidebar takes only what its own sidebar view declares, and a
stack in a sheet takes the look of the bar over the view presenting the sheet.
What stands on the bar is
declared the same way: actions with `.toolbar`, each saying where it stands
with `.placement`, and a view in the title's place with `.titleView`
([Toolbars](navigation-and-presentation.md#toolbars)). A Mac window in full
screen keeps its toolbar standing in the system's own full-screen bar: macOS
draws that bar itself, and neither `barBackground` nor the window's background
reaches it.

A sidebar view's sidebar page names the application where the platform's chrome
does: its title - the application's name where it says none - and its picture
as the application's mark. WinUI shows them in its title bar's title and icon,
and heads the detail's page with its own title; the sidebar's own bar shows
them on Android, and its title on iPadOS, GNOME and the Web. A Mac window names
no application of itself: AppKit shows at the trailing edge of the title bar
only what the sidebar's page says. The visible page's title still names the
window to the system.
[BarElement](../controls/tiers/BarElement.md) lists each value of the bar's
look and [BarScrollEdgeElement](../controls/tiers/BarScrollEdgeElement.md) its
edge, and the page of each arrangement wearing them says what each host does
with it.

## Reading support status

The types above define StateUI's cross-platform vocabulary. They do not make a
blanket implementation claim. The platform matrix counts each element's
members by mark, and the [control dictionary](../controls/README.md) marks
each member per host; a partial member shows ☑️ or ◐, and an empty cell means
not realized or not yet run.

Current native evidence for sessions, lifecycle, geometry, and restoration is
tracked in [Platform contract](../platform-contract.md).
