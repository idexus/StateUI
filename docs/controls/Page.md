<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# Page

What a container shows as a screen: a window's page, a stack's root and destinations, a tab, either half of a sidebar view, a sheet.

```swift
struct NotePage: View {
    var body: some View {
        Text("Nothing written yet.")
            .pageTitle("Note")
            .showsBackButton(true)
    }
}
```

## What a page is

Nobody writes a page: a window, a stack, a tab, a sidebar view's halves and a sheet each put the view they show on one.
The view says what its page is by modifiers:

```swift
struct NotePage: View {
    @State private var text = ""
    @State private var edited = false

    var body: some View {
        TextEditor($text)
            .onTextChanged { _ in edited = true }
            .pageTitle(edited ? "Note, edited" : "Note")
            .toolbar {
                Button("Save") { edited = false }
                    .isEnabled(edited)
            }
    }
}
```

| Modifier | Says |
| --- | --- |
| `.pageTitle` | the title on the bar, the tab's caption, the window's name |
| `.pageIcon` | the picture of a tab |
| `.pageBackground` | what the whole page is made of: a color, a gradient, a blur |
| `.toolbar`, `.toolbar(.bottom)` | its actions, on the bar at its top or its foot |
| `.menuBar` | its menus |
| `.showsNavigationBar(false)`, `.showsTitle(false)` | hides the bar, or the title alone |
| `.showsBackButton(false)`, `.backButtonTitle` | the way back to it, or from it |
| `.showsCloseButton(false)` | takes the close button off the bar of a sheet's stack; Escape and a swipe still close the sheet |
| `.pageTitlePosition(.start)` | the title right after the way back |

`.toolbar`, `.menuBar`, `.overlays` and `.sheet` may be on any view of the page, beside the state they follow. The
others are heard from the view the page shows or from its `body`; written further in they say nothing, and the log says so.

## Coming and going

```swift
struct Feed: View {
    @State private var posts: [String] = []
    @State private var visits = 0

    var body: some View {
        VStack { ForEach(posts) { Text($0) } }
            .onAppearing { visits += 1 }
            .onCreated {
                try await Task.sleep(for: .milliseconds(200))
                posts = ["First", "Second"]
            }
    }
}
```

| Handler | Runs |
| --- | --- |
| `.onCreated` | once, as the view is made: load what it shows |
| `.onAppearing`, `.onDisappearing` | each time the page comes into sight or is covered, a tab's too |
| `.onNavigatedTo`, `.onNavigatedFrom` | once a push or a pop has arrived; once a page pushed over this one covers it |

## Where platforms differ

- Android, GNOME and Windows show the way back as an arrow with no words, so `.backButtonTitle` is not seen there.
- On iPhone, iPad and Android, a standalone page in a window gets a top bar for a toolbar action or a search
  field. On iPhone, [`.menuBar`](MenuBar.md#where-platforms-differ) alone also adds a bar with a **More** button.
  On desktop and the Web, a title alone can appear in the window's bar.
- To show a top bar in a sheet, wrap its content in a [NavigationStack](NavigationStack.md).

## On each host

Layer: `adaptive`. Every base host presents it by its platform's conventions, keeping StateUI's state contract.

Inherits: [IconElement](tiers/IconElement.md) · [BackgroundElement](tiers/BackgroundElement.md) · [PageElement](tiers/PageElement.md) · [OpenedLinkElement](tiers/OpenedLinkElement.md) · [WindowCloseElement](tiers/WindowCloseElement.md)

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
<thead><tr><th>Host</th><th>Created</th><th>Members (15)</th><th>Realization</th></tr></thead>
<tbody><tr></tr><tr><td>AppKit</td><td align="center">✅</td><td>11 ✅ · 1 ✓</td><td>custom <code>NSView</code></td></tr></tbody>
<tbody><tr></tr><tr><td>UIKit</td><td align="center">✅</td><td>14 ✅ · 1 ✓</td><td><code>UIViewController</code></td></tr></tbody>
<tbody><tr></tr><tr><td>Android Views</td><td align="center">✅</td><td>13 ✅ · 1 ✓ · 1 –</td><td>custom <code>ViewGroup</code></td></tr></tbody>
<tbody><tr></tr><tr><td>WinUI 3</td><td align="center">✅</td><td>13 ✅ · 1 ✓ · 1 –</td><td>custom <code>Panel</code></td></tr></tbody>
<tbody><tr></tr><tr><td>GTK 4</td><td align="center">✅</td><td>13 ✅ · 1 ✓ · 1 –</td><td>custom <code>GtkWidget</code> in an <code>AdwToolbarView</code></td></tr></tbody>
<tbody><tr></tr><tr><td>Web</td><td align="center">✅</td><td>13 ✅ · 1 ✓</td><td><code>&lt;section&gt;</code></td></tr></tbody>
</table>

Declared in `lib/StateUI/Core/Sources/Contracts/Elements/Structure/PageContract.swift`.

## Page's own members

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `appearing` | `.onAppearing` |  | The page is coming on screen. |
| `backButtonTitle` | `.backButtonTitle(_:)` | `String` | What the back affordance says on the page pushed above this one. |
| `disappearing` | `.onDisappearing` |  | The page is leaving the screen. |
| `showsBackButton` | `.showsBackButton(_:)` | `Bool` | Whether the page offers a way back. |
| `showsCloseButton` | `.showsCloseButton(_:)` | `Bool` | Whether the bar over the page, standing in a sheet, offers a button closing the sheet. |
| `showsNavigationBar` | `.showsNavigationBar(_:)` | `Bool` | Whether the bar shows above the page. |
| `showsTitle` | `.showsTitle(_:)` | `Bool` | Whether the page shows its title - on its bar, or over its content where the bar names the application; it names the window and the way back all the same. |
| `titlePosition` | `.pageTitlePosition(_:)` | `TitlePosition`: `.automatic`, `.start` | Where the page's title stands on its bar: where the platform stands it, or at the bar's start. |
| `navigatedFrom` | `.onNavigatedFrom` |  | The user has left the page for another. |
| `navigatedTo` | `.onNavigatedTo` |  | The user has arrived at the page. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.

How far each platform takes them:

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td><code>onAppearing</code> (<code>appearing</code>)</td><td>event</td><td></td><td>adaptive</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>backButtonTitle</code></td><td>property</td><td><code>String</code></td><td>adaptive</td><td align="center">·</td><td align="center">✅</td><td align="center">–</td><td align="center">–</td><td align="center">–</td><td align="center">·</td></tr>
<tr><td colspan="9">AppKit: cannot read backButtonTitle of Page - AppKit's driver has no path for it yet<br>Android Views: Android's way back in the bar is an arrow, with no words.<br>WinUI 3: WinUI's way back is an arrow, with no words.<br>GTK 4: GNOME's way back in the bar is an arrow, with no words.<br>Web: cannot read backButtonTitle of Page - the Web's driver has no path for it yet</td></tr></tbody>
<tbody><tr></tr><tr><td><code>onDisappearing</code> (<code>disappearing</code>)</td><td>event</td><td></td><td>adaptive</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td><code>showsBackButton</code></td><td>property</td><td><code>Bool</code></td><td>adaptive</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td><code>showsCloseButton</code></td><td>property</td><td><code>Bool</code></td><td>adaptive</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>showsNavigationBar</code></td><td>property</td><td><code>Bool</code></td><td>adaptive</td><td align="center">·</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: cannot read showsNavigationBar of Page - AppKit's driver has no path for it yet</td></tr></tbody>
<tbody><tr></tr><tr><td><code>showsTitle</code></td><td>property</td><td><code>Bool</code></td><td>adaptive</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td><code>titlePosition</code></td><td>property</td><td><code>TitlePosition</code></td><td>adaptive</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td><code>onNavigatedFrom</code> (<code>navigatedFrom</code>)</td><td>event</td><td></td><td>adaptive</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td><code>onNavigatedTo</code> (<code>navigatedTo</code>)</td><td>event</td><td></td><td>adaptive</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
</table>

## From [IconElement](tiers/IconElement.md)

The picture an element shows beside or for its words: a button's, a toolbar label's, a menu entry's, a page's.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>icon</code></td><td>property</td><td><code>ImageSource</code></td><td>adaptive</td><td align="center">·</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: cannot read icon of Page - AppKit's driver has no path for it yet</td></tr></tbody>
</table>

## From [BackgroundElement](tiers/BackgroundElement.md)

What an element is painted on: a view's, a page's, a window's, a bar item's and a run of text's background.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td><code>background</code></td><td>property</td><td><code>Material</code></td><td>adaptive</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
</table>

## From [PageElement](tiers/PageElement.md)

What a page shows about itself - a title and a picture where another container presents it as an item, and what it stands on - the links its window is given and whether that window may close.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td><code>title</code></td><td>property</td><td><code>String</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
</table>

## From [OpenedLinkElement](tiers/OpenedLinkElement.md)

What hears the links its window is given: a link opened into the application - one chosen elsewhere, its scheme the application's - goes to the window it names, else the one the user came to last, and every page and arrangement there that hears links takes it.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>onLinkOpened</code> (<code>linkOpened</code>)</td><td>event</td><td><code>String</code></td><td>adaptive</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: openLink on Page: the host's entry the application's delegate calls, no Apple event sent<br>UIKit: only through the host's own: openLink on Page: the host's entry the scene's delegate calls, as no URL context can be made<br>Android Views: only through the host's own: openLink on Page: the host's entry the activity's intent reaches, no intent sent<br>WinUI 3: only through the host's own: openLink on Page: the relay's report of an activation told the driver's address, no activation<br>GTK 4: only through the host's own: openLink on Page: the host's entry the application's open signal reaches, no file opened<br>Web: only through the host's own: openLink on Page: the host's entry the page's address with a fragment reaches, no address loaded</td></tr></tbody>
</table>

## From [WindowCloseElement](tiers/WindowCloseElement.md)

What is asked before its window closes: a page, and an arrangement standing where a page stands, that answers whether the window it stands in may close - asked by its user's request and by a program's `close()` alike, once for every request made while it answers.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td><code>onWindowCloseRequested</code> (<code>windowCloseRequested</code>)</td><td>event</td><td></td><td>structure</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
</table>
