<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# TabView

A page showing several pages, one at a time, with a bar to choose between them.

```swift
struct Tab: View {
    let name: String

    var body: some View {
        Text("Nothing in \(name)").pageTitle(name)
    }
}

@State var shown = "Today"

TabView(["Today", "Archive"]) { name in Tab(name: name) }.selection($shown)
```

## A page for each tab

The tabs are your own values, and a closure gives each its page. The page says its tab's words and picture:

```swift
enum Place: CaseIterable { case notes, search }

struct Main: View {
    @State private var place = Place.notes

    var body: some View {
        TabView(Place.allCases) { place in
            switch place {
            case .notes:
                Text("Notes").pageTitle("Notes").pageIcon(.home)
            case .search:
                Text("Search").pageTitle("Search").pageIcon(.search)
            }
        }
        .selection($place)
    }
}
```

Writing `place` shows another tab; the user's choice writes it, and `.onSelectionChanged` hears that alone. Each page is
kept as the user left it.

## A stack in each tab

Give each tab a path of its own, so going forward in one leaves the others where they were:

```swift
struct Mail: View {
    enum Box: CaseIterable { case inbox, sent }

    @State private var inbox: [Int] = []
    @State private var sent: [Int] = []

    var body: some View {
        TabView(Box.allCases) { box in
            let path = box == .inbox ? $inbox : $sent
            NavigationStack(path) {
                Button("Open the first") { path.wrappedValue.append(1) }
                    .pageTitle(box == .inbox ? "Inbox" : "Sent")
            } destination: { number in
                Text("Message \(number)").pageTitle("Message \(number)")
            }
            .pageTitle(box == .inbox ? "Inbox" : "Sent")
            .pageIcon(box == .inbox ? .mail : .share)
        }
    }
}
```

Where the tabs stand alone in a window, a tab's page has a bar of its own on an iPhone, an iPad and Android while it has
an action or a search to show. A desktop's window and the Web's show it on their own bar. Tabs alone in a sheet have no
bar at the top: put a stack around the tabs, or in the tab.

## Tabs that change

The list may come from a state. A tab is known by its value, not its place: moved, it stays the one shown; when the one
shown goes, another shows and the selection follows it.

A bar of tabs that only switches what one page shows is a [Picker](Picker.md) of the kind `.tabBar`.

## Where platforms differ

- A Mac shows the tabs in a row under the window's toolbar, an iPad at the top, a phone at the foot.
- An iPhone shows up to five tabs. With six or more the first four stand beside the system's More, which lists the
  others.

## On each host

Layer: `adaptive`. Every base host presents it by its platform's conventions, keeping StateUI's state contract.

Inherits: [AutomationElement](tiers/AutomationElement.md) · [IconElement](tiers/IconElement.md) · [BackgroundElement](tiers/BackgroundElement.md) · [BarElement](tiers/BarElement.md) · [BottomBarElement](tiers/BottomBarElement.md) · [PageElement](tiers/PageElement.md) · [OpenedLinkElement](tiers/OpenedLinkElement.md) · [WindowCloseElement](tiers/WindowCloseElement.md)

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
<tbody><tr></tr><tr><td>AppKit</td><td align="center">✅</td><td>6 ✅ · 2 ☑️ · 2 ✓ · 4 –</td><td><code>NSTabView</code>: tabless under a full-width select-one <code>NSSegmentedControl</code> beneath the toolbar - the sidebar view detail's <code>NSSplitViewItemAccessoryViewController</code> where the tabbed view stands in a sidebar view's detail, else the title bar's bottom accessory - with top tabs where no window serves it</td></tr></tbody>
<tbody><tr></tr><tr><td>UIKit</td><td align="center">✅</td><td>10 ✅ · 1 ✓ · 4 –</td><td><code>UITabBarController</code></td></tr></tbody>
<tbody><tr></tr><tr><td>Android Views</td><td align="center">✅</td><td>8 ✅ · 2 ☑️ · 1 ✓ · 4 –</td><td>custom <code>ViewGroup</code> + <code>LinearLayout</code> tab row</td></tr></tbody>
<tbody><tr></tr><tr><td>WinUI 3</td><td align="center">✅</td><td>9 ✅ · 1 ☑️ · 1 ✓ · 4 –</td><td>custom <code>Panel</code> under a <code>SelectorBar</code></td></tr></tbody>
<tbody><tr></tr><tr><td>GTK 4</td><td align="center">✅</td><td>7 ✅ · 1 ☑️ · 1 ✓ · 5 –</td><td><code>GtkStack</code> under an <code>AdwToggleGroup</code></td></tr></tbody>
<tbody><tr></tr><tr><td>Web</td><td align="center">✅</td><td>13 ✅ · 1 ☑️ · 1 ✓</td><td>ARIA <code>tablist</code> of <code>&lt;button&gt;</code> tabs</td></tr></tbody>
</table>

Declared in `lib/StateUI/Core/Sources/Contracts/Elements/Navigation/TabViewContract.swift`.

## TabView's own members

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `selectedTab` | `.selection(_:)` | `Int` | Which tab is showing, counted from zero; -1 where the selection names a tab that is not there. |
| `selectedTabChanged` | `.onSelectionChanged` | `Int` | The user selected another tab, the one it carries. |
| `tabShownInstead` |  | `Int` | The tab the view shows instead of the one the selection named, which is not there: the selection follows it, and the user chose nothing. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.

How far each platform takes them:

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>selectedTab</code></td><td>property</td><td><code>Int</code></td><td>structure</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: read selectedTab of TabView: the host's tab selection, not the tab view's</td></tr></tbody>
<tbody><tr></tr><tr><td><code>onSelectionChanged</code> (<code>selectedTabChanged</code>)</td><td>event</td><td><code>Int</code></td><td>adaptive</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td><code>tabShownInstead</code></td><td>event</td><td><code>Int</code></td><td>structure</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
</table>

## From [AutomationElement](tiers/AutomationElement.md)

What an element the platform's automation meets has - a drawn element, a menu's entry or a bar's item, an arrangement of pages: the name automation finds it by.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>accessibilityIdentifier</code></td><td>property</td><td><code>String</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td></tr>
<tr><td colspan="9">GTK 4: GTK 4 tells assistive technology no identifier before 4.22, and from 4.22 only a GtkBuilder file's id, which no public call sets on a widget made in code.</td></tr></tbody>
</table>

## From [IconElement](tiers/IconElement.md)

The picture an element shows beside or for its words: a button's, a toolbar label's, a menu entry's, a page's.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>icon</code></td><td>property</td><td><code>ImageSource</code></td><td>adaptive</td><td align="center">·</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: cannot read icon of TabView - AppKit's driver has no path for it yet</td></tr></tbody>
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
<tr><td colspan="9">AppKit: only through the host's own: openLink on TabView: the host's entry the application's delegate calls, no Apple event sent<br>UIKit: only through the host's own: openLink on TabView: the host's entry the scene's delegate calls, as no URL context can be made<br>Android Views: only through the host's own: openLink on TabView: the host's entry the activity's intent reaches, no intent sent<br>WinUI 3: only through the host's own: openLink on TabView: the relay's report of an activation told the driver's address, no activation<br>GTK 4: only through the host's own: openLink on TabView: the host's entry the application's open signal reaches, no file opened<br>Web: only through the host's own: openLink on TabView: the host's entry the page's address with a fragment reaches, no address loaded</td></tr></tbody>
</table>

## From [WindowCloseElement](tiers/WindowCloseElement.md)

What is asked before its window closes: a page, and an arrangement standing where a page stands, that answers whether the window it stands in may close - asked by its user's request and by a program's `close()` alike, once for every request made while it answers.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td><code>onWindowCloseRequested</code> (<code>windowCloseRequested</code>)</td><td>event</td><td></td><td>structure</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
</table>
