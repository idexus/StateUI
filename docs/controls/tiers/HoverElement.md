<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# HoverElement

What an element the pointer comes over and leaves reports: a view, an item on a bar.

```swift
@State var over = false

Rectangle()
    .fill(over ? .steelBlue : .lightGray)
    .onPointerEntered { over = true }
    .onPointerExited { over = false }
```

## Under the pointer

`.onPointerEntered` and `.onPointerExited` hear a mouse, a trackpad or a pen come over a view and leave it:

```swift
struct Row: View {
    @State private var over = false
    @State private var removed = false

    var body: some View {
        HStack {
            Text(removed ? "Removed" : "Report.pdf")
            Spacer()
            Button("Remove") { removed = true }
                .opacity(over ? 1 : 0.3)
        }
        .padding(12)
        .onPointerEntered { over = true }
        .onPointerExited { over = false }
    }
}
```

A finger never hovers, so nothing may be reached by hovering alone: the button above is dimmed, not gone. For a look
and nothing more write `.controlState(.hovered) { $0.background(.gray.opacity(0.12)) }`, on the view or in a style,
which needs no state. Words that explain are a `.tooltip` ([tooltips](../../interface/accessibility.md#tooltips)),
and where in the view the pointer is, `.onPointerMoved` ([pointer](../../interface/gestures.md#pointer)).

## Where platforms differ

- The items of a page's bar tell of the pointer on the Web alone.
- On Windows a web view tells of no pointer: its page takes it.

## Its members

Worn by: [Button](../Button.md) · [Canvas](../Canvas.md) · [Capsule](../Capsule.md) · [ColorPicker](../ColorPicker.md) · [DatePicker](../DatePicker.md) · [Ellipse](../Ellipse.md) · [Grid](../Grid.md) · [Image](../Image.md) · [ItemsView](../ItemsView.md) · [Layout](../Layout.md) · [Line](../Line.md) · [Map](../Map.md) · [Path](../Path.md) · [Picker](../Picker.md) · [Polygon](../Polygon.md) · [Polyline](../Polyline.md) · [ProgressBar](../ProgressBar.md) · [Rectangle](../Rectangle.md) · [SafeAreaInset](../SafeAreaInset.md) · [ScrollView](../ScrollView.md) · [SearchField](../SearchField.md) · [Separator](../Separator.md) · [Slider](../Slider.md) · [Spacer](../Spacer.md) · [Spinner](../Spinner.md) · [SplitView](../SplitView.md) · [Stack](../Stack.md) · [Stepper](../Stepper.md) · [Surface](../Surface.md) · [Text](../Text.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md) · [TimePicker](../TimePicker.md) · [Toggle](../Toggle.md) · [Toolbar](../Toolbar.md) · [ToolbarButton](../ToolbarButton.md) · [ToolbarGroup](../ToolbarGroup.md) · [ToolbarToggle](../ToolbarToggle.md) · [WebView](../WebView.md) · [ZStack](../ZStack.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/HoverElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `pointerEntered` | `.onPointerEntered` |  | A pointer came over it. |
| `pointerExited` | `.onPointerExited` |  | A pointer left it. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
