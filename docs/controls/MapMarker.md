<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# MapMarker

A marker on the map.

```swift
@State var selected = ""

Map(region: MapRegion(center: MapLocation(latitude: 52.2479, longitude: 21.0155), radiusMeters: 1500))
    .markers {
        MapMarker("Royal Castle", at: MapLocation(latitude: 52.2479, longitude: 21.0155))
            .subtitle("Plac Zamkowy 4")
            .onSelected { selected = "castle" }
    }
```

## A marker

A marker marks a place, with a name and a line under it. It is written in a [Map](Map.md)'s `.markers`:

```swift
@State var opened = ""

Map(region: MapRegion(center: MapLocation(latitude: 52.2479, longitude: 21.0155), radiusMeters: 900))
    .markers {
        MapMarker("Royal Castle", at: MapLocation(latitude: 52.2479, longitude: 21.0155))
            .subtitle("Plac Zamkowy 4")
            .meaning(.place)
            .onSelected { opened = "castle" }
            .onDetailsClicked { opened = "castle's details" }
    }
    .height(240)
```

`.onSelected` hears a tap on the marker, `.onDetailsClicked` one on the callout it opens. `.meaning(_:)` says what it
marks - `.place`, `.saved`, `.searchResult` or `.generic` - and the platform draws it so.

Markers made from data each take an `.id`: without one a marker is known by its place in the list, and one put before
the others moves them all.

## On each host

Layer: `provider`. An optional provider supplies it: a package, or the application that registers it with its hosts.

Inherits: [TextElement](tiers/TextElement.md)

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
<thead><tr><th>Host</th><th>Created</th><th>Members (6)</th><th>Realization</th></tr></thead>
<tbody><tr></tr><tr><td>AppKit</td><td align="center">✅</td><td>6 ✅</td><td><code>MKMapView</code> / <code>MKAnnotation</code></td></tr></tbody>
<tbody><tr></tr><tr><td>UIKit</td><td align="center">✅</td><td>4 ✅ · 2 ✓</td><td><code>MKMapView</code> / <code>MKAnnotation</code></td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2">Android Views</td><td align="center">🧩</td><td>6 🧩</td><td>the application's own, registered</td></tr>
<tr><td colspan="3">the application registers its own control</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2">WinUI 3</td><td align="center">🧩</td><td>6 🧩</td><td>the application's own, registered</td></tr>
<tr><td colspan="3">the application registers its own control</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2">GTK 4</td><td align="center">🧩</td><td>6 🧩</td><td>the application's own, registered</td></tr>
<tr><td colspan="3">the application registers its own control</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2">Web</td><td align="center">🧩</td><td>6 🧩</td><td>the application's own, registered</td></tr>
<tr><td colspan="3">the application registers its own control</td></tr></tbody>
</table>

Declared in `lib/StateUI/Core/Sources/Contracts/Elements/Controls/MapMarkerContract.swift`.

## MapMarker's own members

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `detailsClicked` | `.onDetailsClicked` |  | The callout above the marker - its details - was tapped. |
| `location` | in the initializer | `MapLocation` | Where it stands. |
| `meaning` | `.meaning(_:)` | `MapMarkerMeaning`: `.generic`, `.place`, `.saved`, `.searchResult` | What the marker stands for, which decides the icon the platform draws for it. |
| `selected` | `.onSelected` |  | The marker was tapped. |
| `subtitle` | `.subtitle(_:)` | `String` | The line under the title in the callout. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.

How far each platform takes them:

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>onDetailsClicked</code> (<code>detailsClicked</code>)</td><td>event</td><td></td><td>provider</td><td align="center">✅</td><td align="center">✓</td><td align="center">🧩</td><td align="center">🧩</td><td align="center">🧩</td><td align="center">🧩</td></tr>
<tr><td colspan="9">UIKit: only through the host's own: open on MapMarker: the map's delegate told of the callout's button, no touch<br>Android Views, WinUI 3, GTK 4, Web: the application registers its own control</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>location</code></td><td>property</td><td><code>MapLocation</code></td><td>provider</td><td align="center">✅</td><td align="center">✅</td><td align="center">🧩</td><td align="center">🧩</td><td align="center">🧩</td><td align="center">🧩</td></tr>
<tr><td colspan="9">Android Views, WinUI 3, GTK 4, Web: the application registers its own control</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>meaning</code></td><td>property</td><td><code>MapMarkerMeaning</code></td><td>provider</td><td align="center">✅</td><td align="center">✅</td><td align="center">🧩</td><td align="center">🧩</td><td align="center">🧩</td><td align="center">🧩</td></tr>
<tr><td colspan="9">Android Views, WinUI 3, GTK 4, Web: the application registers its own control</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>onSelected</code> (<code>selected</code>)</td><td>event</td><td></td><td>provider</td><td align="center">✅</td><td align="center">✓</td><td align="center">🧩</td><td align="center">🧩</td><td align="center">🧩</td><td align="center">🧩</td></tr>
<tr><td colspan="9">UIKit: only through the host's own: open on MapMarker: the map's delegate told of the callout's button, no touch<br>Android Views, WinUI 3, GTK 4, Web: the application registers its own control</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>subtitle</code></td><td>property</td><td><code>String</code></td><td>provider</td><td align="center">✅</td><td align="center">✅</td><td align="center">🧩</td><td align="center">🧩</td><td align="center">🧩</td><td align="center">🧩</td></tr>
<tr><td colspan="9">Android Views, WinUI 3, GTK 4, Web: the application registers its own control</td></tr></tbody>
</table>

## From [TextElement](tiers/TextElement.md)

The words an element shows: a control's caption, a text's or a field's words, a menu's caption and its items', a bar's label.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>text</code></td><td>property</td><td><code>String</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">🧩</td><td align="center">🧩</td><td align="center">🧩</td><td align="center">🧩</td></tr>
<tr><td colspan="9">Android Views, WinUI 3, GTK 4, Web: the application registers its own control</td></tr></tbody>
</table>
