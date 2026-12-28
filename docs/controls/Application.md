<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# Application

The application at the root of a StateUI tree, and what its host does for it with no control behind it: questions for the user, the files they open and save, what the system launches and what the user shares, the clock and the time zone, the screen reader, the clipboard, what is kept.

```swift
struct NotesApp: Application {
    var body: some Scene { WindowGroup { NotesPage() } }
}

struct NotesPage: View {
    @Environment(\.window) private var window

    var body: some View {
        Button("About", policy: .ignoreWhileRunning) { try await window.alert("Notes", message: "Version 1.0") }
    }
}
```

## The smallest application

```swift
struct NotesApp: Application {
    var body: some Scene {
        WindowGroup { Text("Hello") }
    }
}
```

The body lists scenes; a `WindowGroup` written there is one by itself. What is set before the first view goes into `init`:

```swift
struct Home: View { var body: some View { Text("Home") } }

struct ShopApp: Application {
    @Environment(\.application) private var application

    init() {
        application.styles = StyleSheet { Style<Text>().font(.size(15)) }
        application.motionLaw = .spring(response: .milliseconds(300))
    }

    var body: some Scene {
        WindowGroup { Home() }
    }
}
```

## What it answers and does

Any view reads the running application from the environment:

```swift
struct About: View {
    @Environment(\.application) private var application
    @Environment(\.window) private var window
    @State private var said = ""

    var body: some View {
        VStack {
            Text("\(application.info.name) \(application.info.version)")
            Picker([nil, .light, .dark], selection: application.$theme) { theme in
                theme.map { "\($0)" } ?? "As the system"
            }
            Button("Website", policy: .ignoreWhileRunning) {
                _ = try await application.launch("https://example.com")
            }
            Button("Delete everything", policy: .ignoreWhileRunning) {
                said = try await window.confirm("Delete everything?") ? "Deleted" : "Kept"
            }
            Text(said)
        }
        .spacing(8)
    }
}
```

| You want | Write |
| --- | --- |
| to tell or to ask the user | `window.alert`, `window.confirm`, `window.prompt`, `window.chooseAction` |
| a file the user chooses, or saves | `window.openFile`, `window.saveFile` |
| to share words or an address | `window.share(text:)` |
| the clipboard | `application.clipboard` |
| the time, the day, a zone's distance | `application.clock` |
| another window | `application.openWindow(.kind)` ([Scene](Scene.md)) |
| light or dark, whatever the user chose | `application.theme = .dark` |

Each of them, with its answers and its errors, is in [Asking the platform](../interface/asking-the-platform.md) and
[Applications and sessions](../interface/application-and-sessions.md).

## On each host

Layer: `structure`. It carries structure or protocol data rather than configuring a visual platform object.

Inherits nothing: every member below is its own.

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
<thead><tr><th>Host</th><th>Created</th><th>Members (24)</th><th>Realization</th></tr></thead>
<tbody><tr></tr><tr><td>AppKit</td><td align="center">✅</td><td>11 ✅ · 12 ✓ · 1 –</td><td><code>NSApplication</code> / structure</td></tr></tbody>
<tbody><tr></tr><tr><td>UIKit</td><td align="center">✅</td><td>13 ✅ · 11 ✓</td><td><code>UIApplication</code> / structure, a <code>UIWindowScene</code> per window</td></tr></tbody>
<tbody><tr></tr><tr><td>Android Views</td><td align="center">✅</td><td>10 ✅ · 1 ☑️ · 12 ✓ · 1 –</td><td>structure / structure</td></tr></tbody>
<tbody><tr></tr><tr><td>WinUI 3</td><td align="center">✅</td><td>19 ✅ · 4 ✓ · 1 –</td><td><code>Application</code> / structure</td></tr></tbody>
<tbody><tr></tr><tr><td>GTK 4</td><td align="center">✅</td><td>15 ✅ · 7 ✓ · 1 –</td><td><code>AdwApplication</code> / structure</td></tr></tbody>
<tbody><tr></tr><tr><td>Web</td><td align="center">✅</td><td>16 ✅ · 1 ☑️ · 6 ✓ · 1 –</td><td><code>document</code> / structure</td></tr></tbody>
</table>

Declared in `lib/StateUI/Core/Sources/Contracts/Elements/Structure/ApplicationContract.swift`.

## Application's own members

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `alert` | `window.alert(_:message:accept:)` | `(Name, Name, String, String, String) -> Void` | Tells the user something over a window, with one button that dismisses it: the window, as its scene's key and its own - both empty for the window the user is in - the title, the message and the button's caption. |
| `announce` | `application.announce(_:)` | `(String) -> Void` | Has the platform's screen reader say a text. |
| `cancelCall` |  | `(Int) -> Void` | Stops what the host performs for the call answered under an id: its caller's run ended - a request stopped, a question still waiting its turn dropped. The library sends it; an application calls nothing. |
| `chooseAction` | `window.chooseAction(_:among:caption:destructive:cancel:)` | `(Name, Name, String, [String], Int?, String) -> Int?` | Offers the user a list of actions over a window - the window, the title, each action's caption, the place of the destructive one where there is one, and the cancel's caption - answering the place of the one chosen, or nothing where the choice was cancelled or dismissed. |
| `confirm` | `window.confirm(_:message:accept:cancel:)` | `(Name, Name, String, String, String, String) -> Bool` | Asks the user a yes-or-no question over a window - the window, the title, the message, and the captions that accept and cancel - answering whether it was accepted. |
| `currentTime` | `application.clock.now()` | `() -> [Double]` | The host's local date and time of day, as seven numbers: year, month, day, hour, minute, second, millisecond. |
| `handlerFailed` |  | `(String) -> Void` | A handler's escaped error, reported to the host. |
| `hideOnScreenKeyboard` | `window.hideOnScreenKeyboard()` | `(Name, Name) -> Bool` | Takes the keyboard down from whichever view in a window holds the focus, answering whether one did: the window. |
| `launchAddress` | `application.launch(_:)` | `(String) -> Bool` | Opens an address in the application the system gives it - a web page, a mail address - answering whether one took it. |
| `launchFile` | `file.launch()` | `(ChosenFile) -> Bool` | Opens a file the user chose in the application the system gives its kind, answering whether one took it. |
| `openFiles` | `window.openFiles(types:)` | `(Name, Name, [FileType], Bool) -> [ChosenFile]` | Asks the user for files to open in the dialog over a window - the window, the kinds it shows, none for any, and whether it takes several - answering the files chosen, none where it was cancelled. |
| `persistSceneValue` | `@State(sceneKey:)` | `(Name, Name, MemberValue) -> Void` | A scene key's new value, on its way to the platform's record of that scene: the scene, the key, the value. |
| `persistValue` | `@State(persistentKey:)` | `(Name, MemberValue) -> Void` | A kept key's new value, on its way to the store the host keeps it in. |
| `prompt` | `window.prompt(_:message:accept:cancel:placeholder:initialValue:maximumLength:inputPurpose:)` | `(Name, Name, String, String, String, String, String?, Int?, InputPurpose, String) -> String?` | Asks the user to type something over a window - the window, the title, the message, the captions that accept and cancel, the placeholder, the most characters, what the field is for and what it starts holding - answering the text, or nothing where it was cancelled. |
| `readClipboard` | `application.clipboard.read()` | `() -> String?` | The words on the system's clipboard; nothing where it holds none. |
| `readFile` | `file.read()` | `(ChosenFile, Int?) -> [UInt8]` | Reads a file the user chose: whole where nothing more is said, else at most so many bytes from its start. |
| `replaceFile` | `file.replaceContents(_:)` | `(ChosenFile, [UInt8]) -> DocumentWriteError?` | Replaces an existing document selected by the user. Nil means the provider reported success. |
| `saveFile` | `window.saveFile(_:name:types:)` | `(Name, Name, [UInt8], String, [FileType]) -> ChosenFile?` | Asks the user where to save in the dialog over a window, and writes the contents there - the window, the contents, the name it suggests and the kinds it offers - answering the file saved, or nothing where it was cancelled. |
| `sendRequest` | `application.send(_:)` | `(String, Name, [String], [UInt8]) -> (Int, [String], [UInt8])` | Sends a request through the platform's own networking - the address, the method, the headers as names and values in turn, the body - answering the status, the headers the same way, their names in lowercase, and the body. |
| `share` | `window.share(address:)` | `(Name, Name, String?, String?) -> ShareResult` | Offers words, an address or both to the platform's share sheet over a window - the window, the words, the address - returning the platform's confirmation. |
| `useAccentColor` | `application.accentColor` | `(Color?) -> Void` | Draws the application's controls in its own accent where the user chooses none for the system; nil gives the platform's back. |
| `useTheme` | `application.theme` | `(Theme?) -> Void` | Shows the whole application in a theme - light, dark, or the system's, which follows the user's setting again. |
| `utcOffset` | `application.clock.utcOffset(of:on:)` | `(String?, LocalDate?) -> Int` | How far a zone is from UTC on a day, in minutes: the zone's identifier, the local one where there is none, and the day, now where there is none. |
| `writeClipboard` | `application.clipboard.write(_:)` | `(String) -> Void` | Puts words on the system's clipboard, in place of whatever it held. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.

How far each platform takes them:

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>alert</code></td><td>act</td><td><code>(Name, Name, String, String, String) -&gt; Void</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: read a question: the captions the host keeps, not the alert's buttons<br>UIKit: only through the host's own: read a question: the buttons' captions the host keeps<br>Android Views: only through the host's own: read a question: what the relay keeps of the dialog it showed</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>announce</code></td><td>act</td><td><code>(String) -&gt; Void</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit, UIKit: only through the host's own: read what the screen reader said: the host's own list of what it announced<br>Android Views: only through the host's own: read what the screen reader said: the host's own list of what it handed Android to announce<br>WinUI 3: only through the host's own: read what the screen reader said: the relay's own list of what it handed UI Automation to announce<br>GTK 4: only through the host's own: read what the screen reader said: the host's own list of what it asked GTK to announce</td></tr></tbody>
<tbody><tr></tr><tr><td><code>cancelCall</code></td><td>act</td><td><code>(Int) -&gt; Void</code></td><td>structure</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>chooseAction</code></td><td>act</td><td><code>(Name, Name, String, [String], Int?, String) -&gt; Int?</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: read a question: the captions the host keeps, not the alert's buttons<br>UIKit: only through the host's own: read a question: the buttons' captions the host keeps<br>Android Views: only through the host's own: read a question: what the relay keeps of the dialog it showed</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>confirm</code></td><td>act</td><td><code>(Name, Name, String, String, String, String) -&gt; Bool</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: read a question: the captions the host keeps, not the alert's buttons<br>UIKit: only through the host's own: read a question: the buttons' captions the host keeps<br>Android Views: only through the host's own: read a question: what the relay keeps of the dialog it showed</td></tr></tbody>
<tbody><tr></tr><tr><td><code>currentTime</code></td><td>act</td><td><code>() -&gt; [Double]</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td><code>handlerFailed</code></td><td>act</td><td><code>(String) -&gt; Void</code></td><td>structure</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td><code>hideOnScreenKeyboard</code></td><td>act</td><td><code>(Name, Name) -&gt; Bool</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>launchAddress</code></td><td>act</td><td><code>(String) -&gt; Bool</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: read a file dialog: the host's own panel, held unshown<br>UIKit: only through the host's own: read a file dialog: the host's own record of the picker it presented<br>Android Views: only through the host's own: read a file dialog: the picker the relay holds, which a test never hands the system<br>WinUI 3: only through the host's own: read what was launched: the host's own record of what it handed Windows, which a test holds back from launching<br>GTK 4: only through the host's own: read a file dialog: the dialog the host holds, which a test never shows<br>Web: only through the host's own: read a file dialog: the dialog the relay holds on a page a test drives, which the browser never shows</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>launchFile</code></td><td>act</td><td><code>(ChosenFile) -&gt; Bool</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: read a file dialog: the host's own panel, held unshown<br>UIKit: only through the host's own: read a file dialog: the host's own record of the picker it presented<br>Android Views: only through the host's own: read a file dialog: the picker the relay holds, which a test never hands the system<br>WinUI 3: only through the host's own: read what was launched: the host's own record of what it handed Windows, which a test holds back from launching<br>GTK 4: only through the host's own: read a file dialog: the dialog the host holds, which a test never shows<br>Web: only through the host's own: read a file dialog: the dialog the relay holds on a page a test drives, which the browser never shows</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>openFiles</code></td><td>act</td><td><code>(Name, Name, [FileType], Bool) -&gt; [ChosenFile]</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✅</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: read a file dialog: the host's own panel, held unshown<br>UIKit: only through the host's own: read a file dialog: the host's own record of the picker it presented<br>Android Views: only through the host's own: read a file dialog: the picker the relay holds, which a test never hands the system<br>GTK 4: only through the host's own: read a file dialog: the dialog the host holds, which a test never shows<br>Web: only through the host's own: read a file dialog: the dialog the relay holds on a page a test drives, which the browser never shows</td></tr></tbody>
<tbody><tr></tr><tr><td><code>persistSceneValue</code></td><td>act</td><td><code>(Name, Name, MemberValue) -&gt; Void</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td><code>persistValue</code></td><td>act</td><td><code>(Name, MemberValue) -&gt; Void</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>prompt</code></td><td>act</td><td><code>(Name, Name, String, String, String, String, String?, Int?, InputPurpose, String) -&gt; String?</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: read a question: the captions the host keeps, not the alert's buttons<br>UIKit: only through the host's own: read a question: the buttons' captions the host keeps<br>Android Views: only through the host's own: read a question: what the relay keeps of the dialog it showed</td></tr></tbody>
<tbody><tr></tr><tr><td><code>readClipboard</code></td><td>act</td><td><code>() -&gt; String?</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>readFile</code></td><td>act</td><td><code>(ChosenFile, Int?) -&gt; [UInt8]</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✅</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: read a file dialog: the host's own panel, held unshown<br>UIKit: only through the host's own: read a file dialog: the host's own record of the picker it presented<br>Android Views: only through the host's own: read a file dialog: the picker the relay holds, which a test never hands the system<br>GTK 4: only through the host's own: read a file dialog: the dialog the host holds, which a test never shows<br>Web: only through the host's own: read a file dialog: the dialog the relay holds on a page a test drives, which the browser never shows</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>replaceFile</code></td><td>act</td><td><code>(ChosenFile, [UInt8]) -&gt; DocumentWriteError?</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✅</td><td align="center">✓</td><td align="center">–</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: read a file dialog: the host's own panel, held unshown<br>UIKit: only through the host's own: read a file dialog: the host's own record of the picker it presented<br>Android Views: only through the host's own: read a file dialog: the picker the relay holds, which a test never hands the system<br>GTK 4: only through the host's own: read a file dialog: the dialog the host holds, which a test never shows<br>Web: A browser download exports a copy and grants no write access.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>saveFile</code></td><td>act</td><td><code>(Name, Name, [UInt8], String, [FileType]) -&gt; ChosenFile?</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✅</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: read a file dialog: the host's own panel, held unshown<br>UIKit: only through the host's own: read a file dialog: the host's own record of the picker it presented<br>Android Views: only through the host's own: read a file dialog: the picker the relay holds, which a test never hands the system<br>GTK 4: only through the host's own: read a file dialog: the dialog the host holds, which a test never shows<br>Web: only through the host's own: read a file dialog: the dialog the relay holds on a page a test drives, which the browser never shows</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>sendRequest</code></td><td>act</td><td><code>(String, Name, [String], [UInt8]) -&gt; (Int, [String], [UInt8])</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">☑️</td><td align="center">✅</td><td align="center">✅</td><td align="center">☑️</td></tr>
<tr><td colspan="9">Android Views: Android's HttpURLConnection sends OPTIONS, GET, HEAD, POST, PUT, DELETE, TRACE and PATCH only: a request with another method fails with that reason.<br>Web: A page's fetch refuses the methods CONNECT, TRACE and TRACK: a request with one fails with that reason.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>share</code></td><td>act</td><td><code>(Name, Name, String?, String?) -&gt; ShareResult</code></td><td>native</td><td align="center">✓</td><td align="center">✅</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: read a share sheet: the host's own picker, held unshown<br>Android Views: only through the host's own: read a share sheet: what the host holds of a chooser a test never shows<br>WinUI 3: only through the host's own: read a share sheet: what the host holds of a share sheet a test never shows<br>GTK 4: GNOME offers an application no share sheet.<br>Web: only through the host's own: read a share sheet: the share sheet the relay holds on a page a test drives, which the browser never shows</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>useAccentColor</code></td><td>act</td><td><code>(Color?) -&gt; Void</code></td><td>native</td><td align="center">–</td><td align="center">✅</td><td align="center">–</td><td align="center">–</td><td align="center">·</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: The user's accent stands on the Mac: StateUI does not override it with the application's.<br>Android Views: Android draws its controls in the theme's accent, set before the activity starts - from 12 the user's.<br>WinUI 3: The user's accent stands on Windows: StateUI does not override it with the application's.<br>GTK 4: cannot read an accent of the application's - this desktop lets the user choose the accent - GNOME 47 on - and the user's stands</td></tr></tbody>
<tbody><tr></tr><tr><td><code>useTheme</code></td><td>act</td><td><code>(Theme?) -&gt; Void</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td><code>utcOffset</code></td><td>act</td><td><code>(String?, LocalDate?) -&gt; Int</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td><code>writeClipboard</code></td><td>act</td><td><code>(String) -&gt; Void</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
</table>
