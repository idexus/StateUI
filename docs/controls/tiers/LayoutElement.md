<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# LayoutElement

The layout tier for safe areas, clipping, input, focus and child motion.

```swift
VStack {
    Text("Edge to edge")
}
.background(.steelBlue)
.ignoresSafeArea(.all)
.clipsContent(true)
```

## A layout is a view too

A [stack](../Stack.md), a [Grid](../Grid.md), a [ZStack](../ZStack.md), a [SplitView](../SplitView.md) and a
[Layout](../Layout.md) have a [box](BorderElement.md) of their own, and say four things about their children.

| You want | Write |
| --- | --- |
| what sticks out cut at the edge, or at the corners of the shape | `.clipsContent(true)` |
| the page behind to answer beside the layout's own controls | `.letsInputThrough(true)` |
| to know that the user is somewhere inside | `.onFocusWithinChanged` |
| how children come onto a new place | `.layoutBodies(.onChange())` |

```swift
struct Panel: View {
    @State private var title = ""
    @State private var notes = ""
    @State private var active = false

    var body: some View {
        VStack {
            TextField($title).placeholder("Title")
            TextEditor($notes).height(80)
        }
        .spacing(8)
        .padding(12)
        .shape(.roundedRectangle(12))
        .stroke(active ? .accent : .lightGray)
        .onFocusWithinChanged { inside in active = inside }
    }
}
```

Going from one field to the other is no change: the keyboard is still inside.

## Over a page

A layout lies over what is behind it and takes the touch, empty or not. A message with a button, over a map that
should still move, lets it through:

```swift
struct Overview: View {
    @State private var taps = 0
    @State private var told = true

    var body: some View {
        ZStack {
            Rectangle().fill(.lightGray).onTapped { taps += 1 }
            VStack {
                if told {
                    Button("Understood") { told = false }
                        .alignment(horizontal: .center)
                }
                Text("\(taps) taps on the page behind")
            }
            .padding(16)
            .letsInputThrough(true)
        }
        .height(200)
    }
}
```

Its empty area lets the hand through, and the button in it still answers. `.ignoresInput(true)` takes the button
away too.

## Children on their way

When a layout changes, its children travel to their new places. `.layoutBodies(.onChange(response:
.milliseconds(320), damping: 0.8))` has them arrive on a spring, `.followsLayout()` lag behind a neighbor that
grows, and `.none` puts them there at once; one child says its own by `.layoutBody(_:)` ([how children come onto their
places](../../interface/layout.md#how-children-come-onto-their-places)).

## Its members

Wears: [View](View.md) · [BorderElement](BorderElement.md) · [SafeAreaElement](SafeAreaElement.md)

Worn by: [Grid](../Grid.md) · [Layout](../Layout.md) · [SplitView](../SplitView.md) · [Stack](../Stack.md) · [ZStack](../ZStack.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Tiers/LayoutElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `clipsContent` | `.clipsContent(_:)` | `Bool` | Whether children are cut off at the layout's edges. |
| `letsInputThrough` | `.letsInputThrough(_:)` | `Bool` | Whether input on the layout's own empty space passes to what is under it. |
| `layoutBodies` | `.layoutBodies(_:)` | `LayoutBody` | How each child comes onto the place the layout gives it, unless the child says its own (`ViewContract.layoutBody`); where the layout says none, under the layout's motion. |
| `focusWithinChanged` | `.onFocusWithinChanged` | `Bool` | The keyboard focus entered or left this layout, including any view inside it. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
