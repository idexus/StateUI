<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# BottomBarElement

Sets the item appearance and group spacing of the bottom toolbar. Use `at: .bottom` to override a setting that applies to both bars.

```swift
struct Files: View {
    @State private var path: [Int] = []

    var body: some View {
        NavigationStack($path) {
            Text("Files")
                .toolbar(.bottom) { Button("Open file 1") { path.append(1) } }
        } destination: { file in
            Text("File \(file)")
        }
        .barItemLook(.plain)
        .barItemLook(.glass, at: .bottom)
    }
}
```

## Styling the bottom bar

Add actions with `.toolbar(.bottom)`. On the Web, use `at: .bottom` to give them a different
[appearance](BarElement.md) from the actions at the top.

```swift
@State var path: [Int] = []

NavigationStack($path) {
    Text("Choose a file")
        .toolbar { Button("Open first") { path.append(1) } }
        .toolbar(.bottom) { Button("Open last") { path.append(10) } }
} destination: { file in
    Text("File \(file)")
}
.barItemLook(.plain)
.barItemLook(.glass, at: .bottom)
```

| You want | Write |
| --- | --- |
| both bars alike | `.barItemLook(.plain)` |
| glass on the bottom bar | `.barItemLook(.glass, at: .bottom)` after it |
| the top alone | `.barItemLook(.glass, at: .top)` |
| more space between groups at the bottom | `.barGroupSpacing(16, at: .bottom)` |

The last modifier for each bar wins. Set the shared look first, then override one edge.
Nested stacks, tabs and sidebars inherit the settings they leave unspecified.

An inline `Toolbar` is a single bar. Omit `at:` there or the code will not compile.

## Where platforms differ

On the Web, **Open first** looks plain and **Open last** uses glass. The other platforms use
their own appearance and spacing for both bars.

## Its members

Worn by: [NavigationStack](../NavigationStack.md) · [SidebarView](../SidebarView.md) · [TabView](../TabView.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/BottomBarElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `bottomBarItemLook` | `.barItemLook(_:)` `.barItemLook(_:at:)` | `BarItemLook`: `.automatic`, `.glass`, `.plain`, `.rounded` | How the items of the bar at a page's foot stand, where the host draws them itself. |
| `bottomBarGroupSpacing` | `.barGroupSpacing(_:)` `.barGroupSpacing(_:at:)` | `Double` | The room between the groups of the bar at a page's foot, where the host draws the bar itself. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
