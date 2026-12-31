<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# BottomBarElement

What an arrangement declares of the bar at its pages' foot apart from the one at their top: `BarElementContract` is the top's, and a word said of both bars stands in each.

```swift
struct Files: View {
    @State private var path: [Int] = []

    var body: some View {
        NavigationStack($path) {
            Text("Files")
                .toolbar(.bottom) { Button("Print") {} }
        } destination: { file in
            Text("File \(file)")
        }
        .barItemLook(.plain)
        .barItemLook(.glass, at: .bottom)
    }
}
```

## One bar of the two

A page has a bar at its top and, with `.toolbar(.bottom)`, one at its foot. A [bar's look](BarElement.md) is said of
both, and `at:` says it of one:

```swift
struct Files: View {
    @State private var path: [Int] = []

    var body: some View {
        NavigationStack($path) {
            Button("Open file 1") { path.append(1) }
                .pageTitle("Files")
                .toolbar { Button("Share") {} }
                .toolbar(.bottom) { Button("Print") {} }
        } destination: { file in
            Text("File \(file)").pageTitle("File \(file)")
        }
        .barItemLook(.plain)
        .barItemLook(.glass, at: .bottom)
    }
}
```

| You want | Write |
| --- | --- |
| both bars alike | `.barItemLook(.plain)` |
| the foot apart | `.barItemLook(.glass, at: .bottom)` after it |
| the top alone | `.barItemLook(.glass, at: .top)` |
| the groups at the foot further apart | `.barGroupSpacing(16, at: .bottom)` |

Of two words said of one bar the later stands, so write the one with no edge first: after it, it is both bars' again.
Another arrangement inside this one says each bar's anew, and a bar it says nothing of keeps this one's.

A `Toolbar` among views is one bar: `at:` does not compile there.

## Where platforms differ

The Web follows it. The other platforms' bars keep their own look and room, at the top and at the foot.

## Its members

Worn by: [NavigationStack](../NavigationStack.md) · [SidebarView](../SidebarView.md) · [TabView](../TabView.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/BottomBarElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `bottomBarItemLook` | `.barItemLook(_:)` `.barItemLook(_:at:)` | `BarItemLook`: `.automatic`, `.glass`, `.plain`, `.rounded` | How the items of the bar at a page's foot stand, where the host draws them itself. |
| `bottomBarGroupSpacing` | `.barGroupSpacing(_:)` `.barGroupSpacing(_:at:)` | `Double` | The room between the groups of the bar at a page's foot, where the host draws the bar itself. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
