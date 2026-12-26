<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# SidebarView

A page holding two: a sidebar at the side and the page beside it.

```swift
struct MainPage: View {
    @State private var showsFolders = true

    var body: some View {
        SidebarView {
            Text("Folders")
        } detail: {
            Text("Notes")
        }
        .showsSidebar($showsFolders)
    }
}
```

## Two pages

A list of places beside the page they open. In a wide window both are side by side; in a narrow one, and on a phone, the
sidebar slides over the detail.

```swift
struct Folders: View {
    @State private var folder = "Inbox"
    @State private var shown = true
    @State private var overlays = false

    var body: some View {
        SidebarView {
            ItemsView(["Inbox", "Archive", "Trash"]) { Text($0).padding(12) }
                .onItemActivated { name in
                    folder = name
                    if overlays { shown = false }
                }
                .pageTitle("Mail")
        } detail: {
            Text("Nothing in \(folder)").pageTitle(folder)
        }
        .showsSidebar($shown)
        .sidebarOverlays(into: $overlays)
    }
}
```

`.sidebarOverlays(into:)` is the platform's word of whether the sidebar lies over the detail now, so a choice closes it on
a phone and leaves it beside the page on a desktop. Without `.showsSidebar` the platform shows and hides it itself.

A window that starts with room for both opens the sidebar and writes true into the binding, whatever the state began
with. An iPad alone starts as the state says.

## Further pages

A stack goes into the detail, and a choice in the sidebar starts it anew:

```swift
struct Library: View {
    @State private var shelf = "Books"
    @State private var path: [Int] = []

    var body: some View {
        SidebarView {
            VStack {
                ForEach(["Books", "Films"]) { name in
                    Button(name) {
                        shelf = name
                        path = []
                    }
                }
            }
            .pageTitle("Library")
        } detail: {
            NavigationStack($path) {
                Button("Open the first") { path.append(1) }
                    .pageTitle(shelf)
            } destination: { number in
                Text("\(shelf) \(number)").pageTitle("\(shelf) \(number)")
            }
        }
    }
}
```

It is the root of a window or of a sheet, and goes nowhere further in. Its pages name themselves: a title written on the
`SidebarView` says nothing.

## Its bar and its ground

An item of `.toolbar` is over the detail, or over the sidebar with `.placement(.sidebar)`; `.hidesWithSidebar(true)`
takes it away with the sidebar. `.showsSidebarToggle(false)` removes the platform's button: the sidebar then shows and
hides by its state, and by an edge swipe on an iPhone and an iPad, and `.showsSidebarToggle(path.isEmpty)` keeps the
button to the first page of the detail's stack. `.sidebarBackground` and
`.sidebarOverlayBackground` say what the sidebar is made of beside the detail and over it.

Two panels with a divider the user drags, anywhere on a page, are a [SplitView](SplitView.md).

## Where platforms differ

- A Mac hides the sidebar where the window is too narrow for both; it never lies over the detail.
- Android and GNOME blur nothing: a blur shows its color.

## On each host

Layer: `adaptive`. Every base host presents it by its platform's conventions, keeping StateUI's state contract.

Inherits: [AutomationElement](tiers/AutomationElement.md) · [BackgroundElement](tiers/BackgroundElement.md) · [BarElement](tiers/BarElement.md) · [BottomBarElement](tiers/BottomBarElement.md) · [OpenedLinkElement](tiers/OpenedLinkElement.md) · [WindowCloseElement](tiers/WindowCloseElement.md)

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
<thead><tr><th>Host</th><th>Created</th><th>Members (16)</th><th>Realization</th></tr></thead>
<tbody><tr></tr><tr><td>AppKit</td><td align="center">✅</td><td>8 ✅ · 2 ☑️ · 1 ✓ · 5 –</td><td><code>NSSplitViewController</code></td></tr></tbody>
<tbody><tr></tr><tr><td>UIKit</td><td align="center">✅</td><td>9 ✅ · 3 ✓ · 4 –</td><td><code>UISplitViewController</code></td></tr></tbody>
<tbody><tr></tr><tr><td>Android Views</td><td align="center">✅</td><td>4 ✅ · 4 ☑️ · 4 ✓ · 4 –</td><td>custom <code>ViewGroup</code>: a drawer where narrow, beside where wide</td></tr></tbody>
<tbody><tr></tr><tr><td>WinUI 3</td><td align="center">✅</td><td>7 ✅ · 3 ☑️ · 2 ✓ · 4 –</td><td><code>SplitView</code>, the sidebar in its pane: beside the detail from 1008 DIPs, over it where narrower</td></tr></tbody>
<tbody><tr></tr><tr><td>GTK 4</td><td align="center">✅</td><td>6 ✅ · 3 ☑️ · 1 ✓ · 5 –</td><td><code>AdwOverlaySplitView</code></td></tr></tbody>
<tbody><tr></tr><tr><td>Web</td><td align="center">✅</td><td>12 ✅ · 3 ☑️ · 1 ✓</td><td><code>&lt;aside&gt;</code> in a CSS grid: beside the detail from 900px wide, a drawer over it where narrower</td></tr></tbody>
</table>

Declared in `lib/StateUI/Core/Sources/Contracts/Elements/Navigation/SidebarViewContract.swift`.

## SidebarView's own members

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `showsSidebar` | `.showsSidebar(_:)` | `Bool` | Whether the sidebar is showing. |
| `showsSidebarToggle` | `.showsSidebarToggle(_:)` | `Bool` | Whether the sidebar view's bar offers the user its toggle, showing and hiding the sidebar; offered where unwritten. |
| `showsSidebarChanged` | `.showsSidebar(_:)` | `Bool` | The user showed or hid the sidebar, to the value it carries. |
| `sidebarBackground` | `.sidebarBackground(_:)` | `Material` | What the sidebar stands on beside the detail; unwritten, the platform's own there. |
| `sidebarOverlayBackground` | `.sidebarOverlayBackground(_:)` | `Material` | What the sidebar stands on while it slides over the detail; unwritten, the window's background laid over the platform's own surface there. |
| `sidebarOverlays` | `.sidebarOverlays(into:)` | `Bool` | Whether the sidebar lies over the detail rather than beside it, as the platform places it for the room: the host writes it. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.

How far each platform takes them:

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>showsSidebar</code></td><td>property</td><td><code>Bool</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: only through the host's own: read showsSidebar of SidebarView: the split's own flag; the drawer slides on it</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>showsSidebarToggle</code></td><td>property</td><td><code>Bool</code></td><td>adaptive</td><td align="center">✅</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">UIKit: only through the host's own: read showsSidebarToggle of SidebarView: the visibility the host gave UIKit's own sidebar button, which the sidebar view hands out bare</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>showsSidebarChanged</code></td><td>event</td><td><code>Bool</code></td><td>adaptive</td><td align="center">✅</td><td align="center">✅</td><td align="center">✓</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: only through the host's own: toggle on SidebarView: the host's own entry the scrim's tap and the bar's button call<br>WinUI 3: only through the host's own: toggle on SidebarView: the title bar's sidebar toggle chosen as the relay reports it, no button pressed</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>sidebarBackground</code></td><td>property</td><td><code>Material</code></td><td>adaptive</td><td align="center">✅</td><td align="center">✓</td><td align="center">☑️</td><td align="center">☑️</td><td align="center">☑️</td><td align="center">☑️</td></tr>
<tr><td colspan="9">UIKit: only through the host's own: read sidebarBackground of SidebarView: the sidebar view's material for a sidebar beside the detail, which an iPhone's room never shows<br>Android Views: Android blurs nothing behind a view: a blur or glass shows its color.<br>WinUI 3: WinUI has no glass: a pane of glass shows the in-app acrylic at its fallback thickness.<br>GTK 4: GTK blurs nothing inside a window: a blur or glass shows its color.<br>Web: A page has no glass: glass is drawn as the blur as clear as it is, a filter under its color.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>sidebarOverlayBackground</code></td><td>property</td><td><code>Material</code></td><td>adaptive</td><td align="center">–</td><td align="center">✅</td><td align="center">☑️</td><td align="center">☑️</td><td align="center">☑️</td><td align="center">☑️</td></tr>
<tr><td colspan="9">AppKit: A Mac sidebar always stands beside the detail: a window too narrow for both hides it.<br>Android Views: Android blurs nothing behind a view: a blur or glass shows its color.<br>WinUI 3: WinUI has no glass: a pane of glass shows the in-app acrylic at its fallback thickness.<br>GTK 4: GTK blurs nothing inside a window: a blur or glass shows its color.<br>Web: A page has no glass: glass is drawn as the blur as clear as it is, a filter under its color.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>sidebarOverlays</code></td><td>property</td><td><code>Bool</code></td><td>adaptive</td><td align="center">✅</td><td align="center">✅</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: only through the host's own: read sidebarOverlays of SidebarView: the split's own place for the room; the drawer stands by it</td></tr></tbody>
</table>

## From [AutomationElement](tiers/AutomationElement.md)

What an element the platform's automation meets has - a drawn element, a menu's entry or a bar's item, an arrangement of pages: the name automation finds it by.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>accessibilityIdentifier</code></td><td>property</td><td><code>String</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td></tr>
<tr><td colspan="9">GTK 4: GTK 4 tells assistive technology no identifier before 4.22, and from 4.22 only a GtkBuilder file's id, which no public call sets on a widget made in code.</td></tr></tbody>
</table>

## From [BackgroundElement](tiers/BackgroundElement.md)

What an element is painted on: a view's, a page's, a window's, a bar item's and a run of text's background.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>background</code></td><td>property</td><td><code>Material</code></td><td>adaptive</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">·</td><td align="center">✅</td></tr>
<tr><td colspan="9">GTK 4: cannot read background of Page - StateUI draws a page's box on GTK's snapshot, which holds none of its background; its drawing proves it</td></tr></tbody>
</table>

## From [BarElement](tiers/BarElement.md)

What an arrangement declares of the bar while it stands on the visible path: its look.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>barBackground</code></td><td>property</td><td><code>Material</code></td><td>adaptive</td><td align="center">☑️</td><td align="center">✅</td><td align="center">☑️</td><td align="center">☑️</td><td align="center">☑️</td><td align="center">☑️</td></tr>
<tr><td colspan="9">AppKit: The bars' band is painted under the toolbar's own material: a blur or glass shows its color.<br>Android Views: Android blurs nothing behind a view: a blur or glass shows its color.<br>WinUI 3: WinUI has no glass: a bar of glass shows the in-app acrylic at its fallback thickness. A gradient out from a point is drawn over the bar's box as an ellipse.<br>GTK 4: GNOME blurs nothing inside a window: a blur or glass shows its color. A gradient across a corner or out from a point keeps the header bar's proportions as it was painted, not as the window resizes.<br>Web: A page has no glass: glass is drawn as the blur as clear as it is, a filter under its color.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>barForegroundColor</code></td><td>property</td><td><code>Color</code></td><td>adaptive</td><td align="center">☑️</td><td align="center">✅</td><td align="center">☑️</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: Only the title takes it, over a band painted in a bar color; the toolbar's items keep the system's color.<br>Android Views: The actions' words take the bar's light or dark theme, as Android's own bars do; the title, the navigation button and the pictures take the color itself - on a tab row, the selected tab's words.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>barItemLook</code></td><td>property</td><td><code>BarItemLook</code></td><td>adaptive</td><td align="center">–</td><td align="center">–</td><td align="center">–</td><td align="center">–</td><td align="center">–</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: The toolbar's items keep the Mac's own look.<br>UIKit: The bar's buttons keep iOS's own look.<br>Android Views: The toolbar's actions keep Android's own look.<br>WinUI 3: The bar's buttons keep WinUI's own look.<br>GTK 4: A bar's buttons keep libadwaita's own look.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>barGroupSpacing</code></td><td>property</td><td><code>Double</code></td><td>adaptive</td><td align="center">–</td><td align="center">–</td><td align="center">–</td><td align="center">–</td><td align="center">–</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: The Mac's toolbar draws its items in the Mac's own look.<br>UIKit: A bar's items stand in the system's own look.<br>Android Views: A toolbar's actions stand in Android's own look.<br>WinUI 3: A bar's commands stand in WinUI's own look.<br>GTK 4: A bar's buttons stand in libadwaita's own look.</td></tr></tbody>
</table>

## From [BottomBarElement](tiers/BottomBarElement.md)

What an arrangement declares of the bar at its pages' foot apart from the one at their top: `BarElementContract` is the top's, and a word said of both bars stands in each.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>bottomBarItemLook</code></td><td>property</td><td><code>BarItemLook</code></td><td>adaptive</td><td align="center">–</td><td align="center">–</td><td align="center">–</td><td align="center">–</td><td align="center">–</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: The toolbar's items keep the Mac's own look.<br>UIKit: The bar's buttons keep iOS's own look.<br>Android Views: The toolbar's actions keep Android's own look.<br>WinUI 3: The bar's buttons keep WinUI's own look.<br>GTK 4: A bar's buttons keep libadwaita's own look.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>bottomBarGroupSpacing</code></td><td>property</td><td><code>Double</code></td><td>adaptive</td><td align="center">–</td><td align="center">–</td><td align="center">–</td><td align="center">–</td><td align="center">–</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: The Mac's toolbar draws its items in the Mac's own look.<br>UIKit: A bar's items stand in the system's own look.<br>Android Views: A toolbar's actions stand in Android's own look.<br>WinUI 3: A bar's commands stand in WinUI's own look.<br>GTK 4: A bar's buttons stand in libadwaita's own look.</td></tr></tbody>
</table>

## From [OpenedLinkElement](tiers/OpenedLinkElement.md)

What hears the links its window is given: a link opened into the application - one chosen elsewhere, its scheme the application's - goes to the window it names, else the one the user came to last, and every page and arrangement there that hears links takes it.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>onLinkOpened</code> (<code>linkOpened</code>)</td><td>event</td><td><code>String</code></td><td>adaptive</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: openLink on SidebarView: the host's entry the application's delegate calls, no Apple event sent<br>UIKit: only through the host's own: openLink on SidebarView: the host's entry the scene's delegate calls, as no URL context can be made<br>Android Views: only through the host's own: openLink on SidebarView: the host's entry the activity's intent reaches, no intent sent<br>WinUI 3: only through the host's own: openLink on SidebarView: the relay's report of an activation told the driver's address, no activation<br>GTK 4: only through the host's own: openLink on SidebarView: the host's entry the application's open signal reaches, no file opened<br>Web: only through the host's own: openLink on SidebarView: the host's entry the page's address with a fragment reaches, no address loaded</td></tr></tbody>
</table>

## From [WindowCloseElement](tiers/WindowCloseElement.md)

What is asked before its window closes: a page, and an arrangement standing where a page stands, that answers whether the window it stands in may close - asked by its user's request and by a program's `close()` alike, once for every request made while it answers.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td><code>onWindowCloseRequested</code> (<code>windowCloseRequested</code>)</td><td>event</td><td></td><td>structure</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
</table>
