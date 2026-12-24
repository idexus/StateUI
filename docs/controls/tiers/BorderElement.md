<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# BorderElement

What an element draws of its own box: the shape its background, its outline and its cut follow, and the outline.

```swift
VStack {
    Text("Cheese")
    Text("Aged twelve months")
}
.padding(14)
.shape(.roundedRectangle(8))
.stroke(.lightGray)
.lineWidth(1)
```

## The box

A layout, a scroller, a button and a field draw a box of their own: a shape, an outline on it, and the
[background](BackgroundElement.md) that fills it. A card is the layout itself, with nothing around it:

```swift
VStack {
    Text("Cheese").font(.headline)
    Text("Aged twelve months")
}
.spacing(4)
.padding(14)
.background(Color(light: .white, dark: .black))
.shape(.roundedRectangle(12))
.stroke(.lightGray)
.lineWidth(1)
```

| Shape | Is |
| --- | --- |
| `.rectangle`, unless said | square corners |
| `.roundedRectangle(12)` | corners of 12 points, and never more than half the shorter side |
| `.capsule` | round ends at any size: a tag, a pill |
| `.ellipse` | an oval; a circle where the sides are equal |

The outline is drawn inside the box and moves nothing in it: keep the words off it with `.padding`. Nothing is
outlined without a `.stroke`, and `.lineWidth(0)` takes away the frame a platform draws round a button or a field.
From a state, `.stroke($color)` and `.lineWidth($width)` animate.

A shape cuts the background, not what the layout holds. A picture still shows its corners until the layout says
`.clipsContent(true)` ([LayoutElement](LayoutElement.md)). A dashed outline is a [Rectangle](../Rectangle.md)'s.

## Where platforms differ

- A Mac's search field keeps its own frame. A switch and a check box draw themselves everywhere: a box is for a
  toggle of `.kind(.button)`.
- The items of a page's bar take a box on the Web alone.

## Its members

Worn by: [Button](../Button.md) · [Grid](../Grid.md) · [Layout](../Layout.md) · [ScrollView](../ScrollView.md) · [SearchField](../SearchField.md) · [Spacer](../Spacer.md) · [SplitView](../SplitView.md) · [Stack](../Stack.md) · [Surface](../Surface.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md) · [Toggle](../Toggle.md) · [ToolbarButton](../ToolbarButton.md) · [ToolbarGroup](../ToolbarGroup.md) · [ToolbarLabel](../ToolbarLabel.md) · [ToolbarToggle](../ToolbarToggle.md) · [ZStack](../ZStack.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/BorderElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `shape` | `.shape(_:)` | `BoxShape`: `.capsule`, `.ellipse`, `.rectangle`, `.roundedRectangle(_:)` | The shape the element's background, its outline and - where it clips - what it holds follow. |
| `stroke` | `.stroke(_:)` | `Brush` | What the outline is painted with. |
| `lineWidth` | `.lineWidth(_:)` | `Double` | How wide the outline is drawn, in device units. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
