<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# Sheet

A page the platform presents over the window in its native sheet while a state says so, declared by the view presenting it: its child is the page, there while it shows.

```swift
@State var editing = false

Button("Edit") { editing = true }
    .sheet(isPresented: $editing) {
        Button("Done") { editing = false }
    }
```

## A page over the window

A sheet shows while its state is true. The user takes it away too - a swipe, Escape, the way back - and that writes
false, so the state always tells the truth:

```swift
struct Tasks: View {
    @State private var tasks = ["Milk"]
    @State private var adding = false
    @State private var name = ""

    var body: some View {
        VStack {
            ForEach(tasks) { Text($0) }
            Button("Add a task") { adding = true }
        }
        .sheet(isPresented: $adding) {
            VStack {
                TextField($name).placeholder("What needs doing?")
                Button("Add", action: add)
                    .isEnabled(!name.isEmpty)
            }
            .spacing(12)
            .padding(24)
        }
    }

    private func add() {
        tasks.append(name)
        name = ""
        adding = false
    }
}
```

## Showing one of many

`item:` opens a sheet for a value, and nil takes it away:

```swift
struct Contacts: View {
    @State private var opened: String? = nil

    var body: some View {
        ItemsView(["Anna", "Jan", "Ola"]) { Text($0).padding(12) }
            .onItemActivated { opened = $0 }
            .sheet(item: $opened) { name in
                Text("All about \(name)").padding(24)
            }
    }
}
```

## Its bars

The bar at the page's foot, `.toolbar(.bottom)`, shows in any sheet. A bar at the top, with a title, actions and the
button that closes it, comes with a `NavigationStack` in the sheet:

```swift
struct Settings: View {
    @State private var shown = false
    @State private var path: [String] = []

    var body: some View {
        Button("Settings") { shown = true }
            .sheet(isPresented: $shown) {
                NavigationStack($path) {
                    Button("Account") { path.append("Account") }
                        .pageTitle("Settings")
                        .toolbar { Button("Reset") { path = [] } }
                } destination: { name in
                    Text(name).pageTitle(name)
                }
            }
    }
}
```

`.showsCloseButton(false)` takes the bar's close button away. It locks nothing: Escape, a swipe and the way back still
close the sheet, so keep a half-finished answer in the state of the view that shows it. The sheet's own `@State` starts
anew each time it opens.

## Its size

On a wide screen a sheet is as large as its page asks, and at the platform's standard size where the page holds a stack,
tabs, a list or a web view. On a phone it rises from the bottom.

A view holds one sheet; two are written on two views. A few words and a yes or no are
`try await window.confirm("Delete it?")`; something small beside the button that opened it a [Popover](Popover.md).

## On each host

Layer: `adaptive`. Every base host presents it by its platform's conventions, keeping StateUI's state contract.

Inherits: [PresentedElement](tiers/PresentedElement.md)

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
<thead><tr><th>Host</th><th>Created</th><th>Members (2)</th><th>Realization</th></tr></thead>
<tbody><tr></tr><tr><td>AppKit</td><td align="center">✅</td><td>2 ✅</td><td>sheet <code>NSWindow</code></td></tr></tbody>
<tbody><tr></tr><tr><td>UIKit</td><td align="center">✅</td><td>2 ✅</td><td><code>present(_:animated:)</code></td></tr></tbody>
<tbody><tr></tr><tr><td>Android Views</td><td align="center">✅</td><td>2 ✅</td><td><code>FrameLayout</code> sheet over the activity</td></tr></tbody>
<tbody><tr></tr><tr><td>WinUI 3</td><td align="center">✅</td><td>2 ✅</td><td>sheets of <code>ContentDialog</code>'s look in a <code>Grid</code> layer over the window</td></tr></tbody>
<tbody><tr></tr><tr><td>GTK 4</td><td align="center">✅</td><td>2 ✅</td><td><code>AdwDialog</code></td></tr></tbody>
<tbody><tr></tr><tr><td>Web</td><td align="center">✅</td><td>2 ✅</td><td><code>&lt;dialog&gt;</code> with <code>showModal()</code></td></tr></tbody>
</table>

Declared in `lib/StateUI/Core/Sources/Contracts/Elements/Navigation/SheetContract.swift`.

## Sheet's own members

Sheet declares no members of its own.

## From [PresentedElement](tiers/PresentedElement.md)

What a page shown over the one beneath it holds and reports: a sheet, a popover.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td><code>isPresented</code></td><td>property</td><td><code>Bool</code></td><td>adaptive</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td><code>isPresentedChanged</code></td><td>event</td><td><code>Bool</code></td><td>adaptive</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
</table>
