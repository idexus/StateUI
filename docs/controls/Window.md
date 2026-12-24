<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# Window

A window onto a page.

```swift
struct NotesApp: Application {
    var body: some Scene { WindowGroup { MainPage() } }
}

struct MainPage: View {
    @Environment(\.window) private var window

    var body: some View {
        Text("Hello")
            .onCreated {
                window.title = "Notes"
                window.minimumWidth = 480
            }
    }
}
```

## The window a view is in

A window is declared in a [Scene](Scene.md); a view in it reads its session and writes to it:

```swift
struct Editor: View {
    @Environment(\.window) private var window
    @State private var text = ""

    var body: some View {
        TextEditor($text)
            .pageTitle("Draft")
            .onCreated {
                window.width = 900
                window.height = 640
                window.minimumWidth = 480
            }
            .onChanged(window.phase) { _, phase in
                if phase == .background { print("save the draft") }
            }
    }
}
```

| Of the window | Is |
| --- | --- |
| `title` | its name while the page shown has none |
| `x`, `y`, `width`, `height` | where it is and how large; nil leaves it to the user and the platform |
| `minimumWidth` … `maximumHeight` | how far the user may size it |
| `background` | what it is made of behind its pages: a color, a blur of the desktop |
| `phase` | `.active` in use, `.inactive` in sight, `.background` out of sight: save there |
| `close()` | closes it |

`width` and `height` are the room for the content, without the title bar and the toolbar. Each value is a request of
its own: writing one leaves the others as the user has them, and `nil` gives it back to the user and the platform. An
equal minimum and maximum make a size that cannot be changed; a minimum wins over a smaller maximum. A maximum bounds
maximizing too, and a Mac's window that has one takes no full screen.

| Request | Honored on |
| --- | --- |
| `width`, `height`, `minimumWidth`, `minimumHeight` | Mac, Windows, GNOME |
| `x`, `y`, `maximumWidth`, `maximumHeight`, `isMaximizable`, `isMinimizable` | Mac, Windows |

`x` and `y` count from the top left corner of the screen's work area. A background can differ by theme: in
`Material(light: nil, dark: .blur(.thick))` the nil half keeps the platform's own window.

## Asking before it closes

The page answers whether its window may close:

```swift
struct Draft: View {
    @Environment(\.window) private var window
    @State private var text = ""
    @State private var saved = ""

    var body: some View {
        TextEditor($text)
            .onWindowCloseRequested {
                guard text != saved else { return true }
                return try await window.confirm("Discard the changes?", accept: "Discard", cancel: "Keep editing")
            }
    }
}
```

## Where platforms differ

- A place and a size are a desktop's: iPadOS, Android and a browser size their windows themselves, and GNOME places them.
- An iPad's window swiped away and a browser's tab close without asking. Keep what must survive in
  `@State(sceneKey:)`.
- The desktop shows through a window's blur on a Mac and on Windows; elsewhere the blur shows its color.

## On each host

Layer: `structure`. It carries structure or protocol data rather than configuring a visual platform object.

Inherits: [BackgroundElement](tiers/BackgroundElement.md) · [SessionElement](tiers/SessionElement.md) · [LanguageElement](tiers/LanguageElement.md)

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
<tbody><tr></tr><tr><td>AppKit</td><td align="center">✅</td><td>15 ✅ · 2 ☑️ · 5 ✓ · 1 –</td><td><code>NSWindow</code></td></tr></tbody>
<tbody><tr></tr><tr><td>UIKit</td><td align="center">✅</td><td>4 ✅ · 1 ☑️ · 4 ✓ · 9 –</td><td><code>UIWindow</code></td></tr></tbody>
<tbody><tr></tr><tr><td>Android Views</td><td align="center">✅</td><td>3 ✅ · 2 ☑️ · 5 ✓ · 12 –</td><td><code>Activity</code></td></tr></tbody>
<tbody><tr></tr><tr><td>WinUI 3</td><td align="center">✅</td><td>17 ✅ · 1 ☑️ · 5 ✓ · 1 –</td><td><code>Window</code></td></tr></tbody>
<tbody><tr></tr><tr><td>GTK 4</td><td align="center">✅</td><td>9 ✅ · 3 ☑️ · 4 ✓ · 8 –</td><td><code>AdwApplicationWindow</code></td></tr></tbody>
<tbody><tr></tr><tr><td>Web</td><td align="center">✅</td><td>4 ✅ · 1 ☑️ · 4 ✓ · 15 –</td><td>fixed <code>&lt;div&gt;</code> over the browser window</td></tr></tbody>
</table>

Declared in `lib/StateUI/Core/Sources/Contracts/Elements/Structure/WindowContract.swift`.

## Window's own members

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `closeRequested` | `.onWindowCloseRequested(_:)` on a view of its page |  | The window's user asks to close it - its close button, the system's Back - while a page of it is asked first: the window stays, and closes once its pages agree. |
| `created` |  |  | The platform made the window. |
| `destroying` |  |  | The window is going. |
| `floatsOnTop` | `.floatsOnTop(_:)` | `Bool` | Whether the window floats above the application's other windows. |
| `height` | `window.height` | `Double` | How tall the window is, in device units. |
| `hidesWhenInactive` | `.hidesWhenInactive(_:)` | `Bool` | Whether the window hides while another scene of the application is in front. |
| `isMaximizable` | `window.isMaximizable` | `Bool` | Whether the user can make the window fill the screen. |
| `isMinimizable` | `window.isMinimizable` | `Bool` | Whether the user can put the window away. |
| `keyboardVisibilityChanged` | `window.isOnScreenKeyboardVisible` | `Bool` | Whether a docked on-screen keyboard covers part of the window after a change. |
| `maximumHeight` | `window.maximumHeight` | `Double` | The most height the window takes, in device units. |
| `maximumWidth` | `window.maximumWidth` | `Double` | The most width the window takes, in device units. |
| `minimumHeight` | `window.minimumHeight` | `Double` | The least height the window takes, in device units. |
| `minimumWidth` | `window.minimumWidth` | `Double` | The least width the window takes, in device units. |
| `title` | `window.title` | `String` | The window's title. |
| `width` | `window.width` | `Double` | How wide the window is, in device units. |
| `windowKind` | `WindowGroup(.kind) { … }` in a scene | `Name` | What kind of window it is - the kind a scene declares it under. |
| `windowValue` | `application.openWindow(_:value:)` | `String` | The value a window of the kind was opened for, written down with it. |
| `x` | `window.x` | `Double` | Where the window stands across the screen, in device units. |
| `y` | `window.y` | `Double` | Where the window stands down the screen, in device units. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.

How far each platform takes them:

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>closeRequested</code></td><td>event</td><td></td><td>adaptive</td><td align="center">✅</td><td align="center">–</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td></tr>
<tr><td colspan="9">UIKit: UIKit says a window's scene was closed only once it is gone, with no way to keep it: a page is asked by a program's close alone.<br>Android Views: only through the host's own: close on Window: the host told the activity's phase, no activity moved<br>Web: A browser closes a page's tab without waiting for an answer: a page is asked by a program's close alone.</td></tr></tbody>
<tbody><tr></tr><tr><td><code>created</code></td><td>event</td><td></td><td>adaptive</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>destroying</code></td><td>event</td><td></td><td>adaptive</td><td align="center">✅</td><td align="center">✓</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td><td align="center">✓</td></tr>
<tr><td colspan="9">UIKit: only through the host's own: close on Window: the host told the scene's phase, no scene moved<br>Android Views: only through the host's own: close on Window: the host told the activity's phase, no activity moved<br>Web: only through the host's own: close on Window: the notice the browser gives as it leaves the page, told by the driver: a page closes no tab</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>floatsOnTop</code></td><td>property</td><td><code>Bool</code></td><td>adaptive</td><td align="center">✓</td><td align="center">–</td><td align="center">–</td><td align="center">✓</td><td align="center">–</td><td align="center">–</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: bringToFront on Window: the notification AppKit would post, posted by the driver; the window does not move<br>UIKit: iPadOS stacks its windows itself: UIKit keeps none above the others.<br>Android Views: Android stacks windows itself: an activity keeps none above the others.<br>WinUI 3: only through the host's own: bringToFront on Window: the relay's report of the window's state handed to the host, no window activated<br>GTK 4: GTK 4 keeps no window above the others: the desktop stacks them.<br>Web: A page keeps no browser window above the others: the system stacks them.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>height</code></td><td>property</td><td><code>Double</code></td><td>native</td><td align="center">✅</td><td align="center">–</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td></tr>
<tr><td colspan="9">UIKit: iPadOS sizes its windows itself - the user drags a corner: a UIKit scene asks for no size.<br>Android Views: Android sizes an activity's window itself - the user drags its edge: an activity asks for no size.<br>Web: A page sizes no browser window: the user does, and the page fills it.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>hidesWhenInactive</code></td><td>property</td><td><code>Bool</code></td><td>adaptive</td><td align="center">·</td><td align="center">–</td><td align="center">–</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td></tr>
<tr><td colspan="9">AppKit: cannot read isVisible of Window - AppKit's driver has no path for it yet<br>UIKit: iPadOS shows an application's windows itself: UIKit hides none while another is in front.<br>Android Views: Android shows an activity itself: it hides none while another scene of the application is in front.<br>WinUI 3: only through the host's own: bringToFront on Window: the relay's report of the window's state handed to the host, no window activated<br>GTK 4: only through the host's own: bringToFront on Window: the notice GTK's window would give, told by the driver: a desktop moves no window a test shows<br>Web: The browser shows a page whenever its tab shows, whichever other scene of the application is in front.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>isMaximizable</code></td><td>property</td><td><code>Bool</code></td><td>adaptive</td><td align="center">✅</td><td align="center">–</td><td align="center">–</td><td align="center">✅</td><td align="center">–</td><td align="center">–</td></tr>
<tr><td colspan="9">UIKit: Any iPadOS window may fill the screen: UIKit keeps none from it.<br>Android Views: Any Android window may fill the screen: an activity keeps none from it.<br>GTK 4: The desktop fills the screen with any GTK 4 window it can resize: none forbids that alone.<br>Web: A page asks nothing of how the browser's window is resized.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>isMinimizable</code></td><td>property</td><td><code>Bool</code></td><td>adaptive</td><td align="center">✅</td><td align="center">–</td><td align="center">–</td><td align="center">✅</td><td align="center">–</td><td align="center">–</td></tr>
<tr><td colspan="9">UIKit: Any iPadOS window may be put away: UIKit keeps none from it.<br>Android Views: Any Android window may be put away: an activity keeps none from it.<br>GTK 4: GTK 4 asks the desktop to keep no window from being put away.<br>Web: A page asks nothing of how the browser's window is put away.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>keyboardVisibilityChanged</code></td><td>event</td><td><code>Bool</code></td><td>adaptive</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">–</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit, WinUI 3, GTK 4: This host does not receive on-screen keyboard occlusion for its windows.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>maximumHeight</code></td><td>property</td><td><code>Double</code></td><td>native</td><td align="center">✅</td><td align="center"></td><td align="center">–</td><td align="center">✅</td><td align="center">–</td><td align="center">–</td></tr>
<tr><td colspan="9">UIKit: not realized<br>Android Views: Android bounds an activity's window itself: an activity sets it no bound at run time.<br>GTK 4: GTK 4 bounds no window from above.<br>Web: A page bounds no browser window: the user sizes it.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>maximumWidth</code></td><td>property</td><td><code>Double</code></td><td>native</td><td align="center">✅</td><td align="center"></td><td align="center">–</td><td align="center">✅</td><td align="center">–</td><td align="center">–</td></tr>
<tr><td colspan="9">UIKit: not realized<br>Android Views: Android bounds an activity's window itself: an activity sets it no bound at run time.<br>GTK 4: GTK 4 bounds no window from above.<br>Web: A page bounds no browser window: the user sizes it.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>minimumHeight</code></td><td>property</td><td><code>Double</code></td><td>native</td><td align="center">✅</td><td align="center"></td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td></tr>
<tr><td colspan="9">UIKit: not realized<br>Android Views: Android bounds an activity's window itself: an activity sets it no bound at run time.<br>Web: A page bounds no browser window: the user sizes it.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>minimumWidth</code></td><td>property</td><td><code>Double</code></td><td>native</td><td align="center">✅</td><td align="center"></td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td></tr>
<tr><td colspan="9">UIKit: not realized<br>Android Views: Android bounds an activity's window itself: an activity sets it no bound at run time.<br>Web: A page bounds no browser window: the user sizes it.</td></tr></tbody>
<tbody><tr></tr><tr><td><code>title</code></td><td>property</td><td><code>String</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>width</code></td><td>property</td><td><code>Double</code></td><td>native</td><td align="center">✅</td><td align="center">–</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td></tr>
<tr><td colspan="9">UIKit: iPadOS sizes its windows itself - the user drags a corner: a UIKit scene asks for no size.<br>Android Views: Android sizes an activity's window itself - the user drags its edge: an activity asks for no size.<br>Web: A page sizes no browser window: the user does, and the page fills it.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>windowKind</code></td><td>property</td><td><code>Name</code></td><td>structure</td><td align="center">✅</td><td align="center"></td><td align="center"></td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td></tr>
<tr><td colspan="9">UIKit, Android Views: not realized<br>Web: A page is one window: it opens none of a kind.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>windowValue</code></td><td>property</td><td><code>String</code></td><td>structure</td><td align="center">✓</td><td align="center"></td><td align="center"></td><td align="center">✅</td><td align="center">✓</td><td align="center">–</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: read windowValue of Window: the host's restoration record<br>UIKit, Android Views: not realized<br>GTK 4: only through the host's own: read windowValue of Window: the scenes the host keeps for the next start<br>Web: A page is one window: it opens none for a value.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>x</code></td><td>property</td><td><code>Double</code></td><td>structure</td><td align="center">✅</td><td align="center">–</td><td align="center">–</td><td align="center">✅</td><td align="center">–</td><td align="center">–</td></tr>
<tr><td colspan="9">UIKit: iPadOS places its windows itself: a UIKit scene asks for no place.<br>Android Views: Android places an activity's window itself: an activity asks for no place.<br>GTK 4: GNOME places its windows itself: GTK 4 asks no place of the desktop.<br>Web: A page places no browser window: the system does.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>y</code></td><td>property</td><td><code>Double</code></td><td>structure</td><td align="center">✅</td><td align="center">–</td><td align="center">–</td><td align="center">✅</td><td align="center">–</td><td align="center">–</td></tr>
<tr><td colspan="9">UIKit: iPadOS places its windows itself: a UIKit scene asks for no place.<br>Android Views: Android places an activity's window itself: an activity asks for no place.<br>GTK 4: GNOME places its windows itself: GTK 4 asks no place of the desktop.<br>Web: A page places no browser window: the system does.</td></tr></tbody>
</table>

## From [BackgroundElement](tiers/BackgroundElement.md)

What an element is painted on: a view's, a page's, a window's, a bar item's and a run of text's background.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>background</code></td><td>property</td><td><code>Material</code></td><td>adaptive</td><td align="center">☑️</td><td align="center">☑️</td><td align="center">☑️</td><td align="center">☑️</td><td align="center">☑️</td><td align="center">☑️</td></tr>
<tr><td colspan="9">AppKit: A window's glass is drawn as the blur as clear as it is.<br>UIKit: iPadOS draws an application's window opaque: a blur or glass shows its color.<br>Android Views: An activity is opaque by the theme it starts in: a blur or glass shows its color.<br>WinUI 3: WinUI has no glass: a window of glass shows the desktop acrylic at the glass's fallback thickness.<br>GTK 4: GNOME draws its windows opaque: a blur or glass shows its color.<br>Web: A page draws its window opaque: a blur or glass shows its color.</td></tr></tbody>
</table>

## From [SessionElement](tiers/SessionElement.md)

What a scene and a window report of the user's attention: coming to the front, leaving it, going out of sight.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>activated</code></td><td>event</td><td></td><td>adaptive</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: switchAway on Window: the notification AppKit would post, posted by the driver; the window does not move<br>UIKit: only through the host's own: switchAway on Window: the host told the scene's phase, no scene moved<br>Android Views: only through the host's own: switchAway on Window: the host told the activity's phase, no activity moved<br>WinUI 3: only through the host's own: switchAway on Window: the relay's report of the window's state handed to the host, no window activated<br>GTK 4: only through the host's own: switchAway on Window: the notice GTK's window would give, told by the driver: a desktop moves no window a test shows<br>Web: only through the host's own: switchAway on Window: the notice the browser gives as the user goes elsewhere, told by the driver: a page moves no window</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>deactivated</code></td><td>event</td><td></td><td>adaptive</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: switchAway on Window: the notification AppKit would post, posted by the driver; the window does not move<br>UIKit: only through the host's own: switchAway on Window: the host told the scene's phase, no scene moved<br>Android Views: only through the host's own: switchAway on Window: the host told the activity's phase, no activity moved<br>WinUI 3: only through the host's own: switchAway on Window: the relay's report of the window's state handed to the host, no window activated<br>GTK 4: only through the host's own: switchAway on Window: the notice GTK's window would give, told by the driver: a desktop moves no window a test shows<br>Web: only through the host's own: switchAway on Window: the notice the browser gives as the user goes elsewhere, told by the driver: a page moves no window</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>stopped</code></td><td>event</td><td></td><td>adaptive</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">☑️</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: minimize on Window: the notification AppKit would post, posted by the driver; the window does not move<br>UIKit: only through the host's own: minimize on Window: the host told the scene's phase, no scene moved<br>Android Views: only through the host's own: minimize on Window: the host told the activity's phase, no activity moved<br>WinUI 3: only through the host's own: minimize on Window: the relay's report of the window's state handed to the host, no window activated<br>GTK 4: A Wayland desktop tells no window it was minimized, nor brought back.<br>Web: only through the host's own: minimize on Window: the notice the browser gives as the page's tab hides, told by the driver: a page hides no tab</td></tr></tbody>
</table>

## From [LanguageElement](tiers/LanguageElement.md)

The language a branch of the interface is written in: the one a screen reader speaks its words in, and whose rules set them - where they break, how they hyphenate.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>language</code></td><td>property</td><td><code>LanguageTag</code></td><td>adaptive</td><td align="center">☑️</td><td align="center">✅</td><td align="center">☑️</td><td align="center">✅</td><td align="center">☑️</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: A text's words carry it for VoiceOver; AppKit gives no other view a language of its own.<br>Android Views: Android sets the words by it - their breaks, hyphens and the typeface a script falls back to; TalkBack and the keyboard keep the system's language.<br>GTK 4: Pango sets a text's words by it - their breaks, hyphens and the typeface a script falls back to; GTK gives no other widget a language of its own.</td></tr></tbody>
</table>
