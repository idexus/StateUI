<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# Scene

Groups windows that share state. A scene lives from the opening of its first window until its last window closes.

```swift
extension WindowKind where Value == Void {
    static let inspector = WindowKind("notes.inspector")
}

struct NotePage: View {
    let title: String
    var body: some View { Text(title) }
}

struct NotesScene: Scene {
    var body: some Scene {
        WindowGroup { NotePage(title: "Notes") }
        Window(.inspector) { NotePage(title: "Inspector") }
    }
}
```

## Windows that share something

A scene is a set of windows and the state they share. An application whose windows share nothing writes a `WindowGroup` in
its own body and no scene.

```swift
extension WindowKind where Value == Void {
    static let inspector = WindowKind("notes.inspector")
}

extension WindowKind where Value == Int {
    static let note = WindowKind("notes.note")
}

@MainActor
final class Notebook {
    @State var titles = [10: "Groceries", 20: "Trip"]
}

struct NotesScene: Scene {
    @State private var notebook = Notebook()

    var body: some Scene {
        WindowGroup { NoteList() }
            .environment(notebook)
        WindowGroup(.note) { $number in NoteWindow(number: number) }
            .environment(notebook)
        Window(.inspector) { Text("Inspector") }
            .floatsOnTop(true)
    }
}

struct NoteList: View {
    @Environment(\.application) private var application
    @Environment private var notebook: Notebook

    var body: some View {
        VStack {
            ForEach(notebook.titles.keys.sorted()) { number in
                Button(notebook.titles[number] ?? "", policy: .ignoreWhileRunning) {
                    try await application.openWindow(.note, value: number)
                }
            }
        }
    }
}

struct NoteWindow: View {
    let number: Int
    @Environment private var notebook: Notebook

    var body: some View {
        Text(notebook.titles[number] ?? "This note is gone.")
            .pageTitle(notebook.titles[number] ?? "")
    }
}
```

A window comes back at the next launch by its value, so the value names the note itself, 10 or 20, and never its place
in a list ([restoration](../interface/application-and-sessions.md#restoration)).

| Written | Makes |
| --- | --- |
| `WindowGroup { … }` | the window launch opens, and one more for *File ▸ New Window*; one in the application |
| `WindowGroup(.kind) { … }` | as many windows of a kind as are opened |
| `WindowGroup(.kind) { $value in … }` | one window for each value |
| `Window(.kind) { … }` | one window |

## What is whose

| State of | Lives as long as | Seen by |
| --- | --- | --- |
| a view | the view | its window |
| a scene | a window of the scene is open | every window of the scene |
| the application | the application runs | everything |

`@State(sceneKey:)` keeps a value with the scene until the next launch. An object goes to the windows by
`.environment(_:)`. An About window is a scene of its own: `Window(.about) { … }` in the application's body.

## Where platforms differ

- A desktop and an iPad open more windows. A phone, an Android tablet and a browser show one: `openWindow` throws
  `WindowError.unsupported` there, so offer the same thing as a page.
- `.floatsOnTop` is the Mac's and Windows'; `.hidesWhenInactive` a desktop's.

## On each host

Layer: `structure`. It carries structure or protocol data rather than configuring a visual platform object.

Inherits: [SessionElement](tiers/SessionElement.md)

| Mark | Meaning |
| :---: | --- |
| ✅ | Proven by every test of it that ran on that host. |
| ☑️ | Proven, the host recording what is missing. |
| ✓ | Proven only through the host's own entry or record, not the toolkit's; it counts as met. |
| – | Never on that host's family, which meets the contract there. |
| 🧩 | Left to the application, which registers its own control for it with that host. |
| ❌ | A test of it failed. |
| ◐ | Some of its tests proved it, another could not run or read. |
| · | The driver cannot yet do or read what its test needs. |
| ⏸ | Its test waits on a member the host does not realize. |
| ⌛ | Said at another revision of its family than it stands at. |
| empty | Not realized, or no run - the note says which. |

See [the dictionary](README.md) for how a mark is given.

<table>
<thead><tr><th>Host</th><th>Created</th><th>Members (4)</th><th>Realization</th></tr></thead>
<tbody><tr></tr><tr><td>AppKit</td><td align="center">✅</td><td>4 ✅</td><td><code>NSApplication</code> / structure</td></tr></tbody>
<tbody><tr></tr><tr><td>UIKit</td><td align="center">✅</td><td>3 ✅</td><td><code>UIApplication</code> / structure, a <code>UIWindowScene</code> per window</td></tr></tbody>
<tbody><tr></tr><tr><td>Android Views</td><td align="center">✅</td><td>3 ✅</td><td>structure / structure</td></tr></tbody>
<tbody><tr></tr><tr><td>WinUI 3</td><td align="center">✅</td><td>4 ✅</td><td><code>Application</code> / structure</td></tr></tbody>
<tbody><tr></tr><tr><td>GTK 4</td><td align="center">✅</td><td>4 ✅</td><td><code>AdwApplication</code> / structure</td></tr></tbody>
<tbody><tr></tr><tr><td>Web</td><td align="center">✅</td><td>3 ✅ · 1 –</td><td><code>document</code> / structure</td></tr></tbody>
</table>

Declared in `lib/StateUI/Core/Sources/Contracts/Elements/Structure/SceneContract.swift`.

## Scene's own members

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `windowClosed` |  | `String` | The user closed one of the scene's windows, which the key names. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.

How far each platform takes them:

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>windowClosed</code></td><td>event</td><td><code>String</code></td><td>adaptive</td><td align="center">✅</td><td align="center">⏸</td><td align="center"></td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td></tr>
<tr><td colspan="9">UIKit: waits on Window.windowKind, not realized yet<br>Android Views: not realized<br>Web: A page's one window closes with its tab, which hears nothing after.</td></tr></tbody>
</table>

## From [SessionElement](tiers/SessionElement.md)

What a scene and a window report of the user's attention: coming to the front, leaving it, going out of sight.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td><code>activated</code></td><td>event</td><td></td><td>adaptive</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td><code>deactivated</code></td><td>event</td><td></td><td>adaptive</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td><code>stopped</code></td><td>event</td><td></td><td>adaptive</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
</table>
