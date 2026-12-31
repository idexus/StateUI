<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# PaddingElement

The space kept inside an element, around what it holds.

```swift
@State var saved = false

Button("Save") { saved = true }
    .padding(horizontal: 18, vertical: 10)
```

## Room inside

Padding is the room between an element's edge and what it holds; the [margin](View.md) is the room outside, between
it and its neighbors. With a background the difference shows: padding is painted, a margin is not.

```swift
VStack {
    Text("Room inside")
        .padding(16)
        .background(.lightGray)
    Text("Room outside")
        .margin(16)
        .background(.lightGray)
}
```

| Written | Leaves |
| --- | --- |
| `.padding(16)` | 16 points on each side |
| `.padding(horizontal: 16, vertical: 8)` | the same at the start and the end, and above and below |
| `.padding(start: 16, top: 8, end: 0, bottom: 8)` | each side its own; the start is where words begin |

Written twice, the later wins and nothing is added up. From a state it is an `Insets`, `.padding($room)`, which
animates; one side of it is the state's field, `$room.top`.

A picture, a shape and a slider take none, which does not compile: put them in a stack that does.

## Where platforms differ

- A switch and a check box take none; a toggle of `.kind(.button)` does.
- The items of a page's bar take padding on the Web alone.

## Its members

Worn by: [Button](../Button.md) · [Grid](../Grid.md) · [ScrollView](../ScrollView.md) · [SplitView](../SplitView.md) · [Stack](../Stack.md) · [Text](../Text.md) · [Toggle](../Toggle.md) · [ToolbarButton](../ToolbarButton.md) · [ToolbarGroup](../ToolbarGroup.md) · [ToolbarLabel](../ToolbarLabel.md) · [ToolbarToggle](../ToolbarToggle.md) · [ZStack](../ZStack.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/PaddingElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `padding` | `.padding(_:)` | `Insets` | The space inside the element, between its edges and what it holds. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
