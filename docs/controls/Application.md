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
<tbody><tr></tr><tr><td rowspan="2"><code>share</code></td><td>act</td><td><code>(Name, Name, String?, String?) -&gt; Bool</code></td><td>native</td><td align="center">✓</td><td align="center">✅</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: read a share sheet: the host's own picker, held unshown<br>Android Views: only through the host's own: read a share sheet: what the host holds of a chooser a test never shows<br>WinUI 3: only through the host's own: read a share sheet: what the host holds of a share sheet a test never shows<br>GTK 4: GNOME offers an application no share sheet.<br>Web: only through the host's own: read a share sheet: the share sheet the relay holds on a page a test drives, which the browser never shows</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>useAccentColor</code></td><td>act</td><td><code>(Color?) -&gt; Void</code></td><td>native</td><td align="center">–</td><td align="center">✅</td><td align="center">–</td><td align="center">–</td><td align="center">·</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: The user's accent stands on the Mac: StateUI does not override it with the application's.<br>Android Views: Android draws its controls in the theme's accent, set before the activity starts - from 12 the user's.<br>WinUI 3: The user's accent stands on Windows: StateUI does not override it with the application's.<br>GTK 4: cannot read an accent of the application's - this desktop lets the user choose the accent - GNOME 47 on - and the user's stands</td></tr></tbody>
<tbody><tr></tr><tr><td><code>useTheme</code></td><td>act</td><td><code>(Theme?) -&gt; Void</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td><code>utcOffset</code></td><td>act</td><td><code>(String?, CalendarDate?) -&gt; Int</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td><code>writeClipboard</code></td><td>act</td><td><code>(String) -&gt; Void</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
</table>
