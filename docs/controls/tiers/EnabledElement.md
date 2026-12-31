<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# EnabledElement

Whether the user's hand reaches an element: a view, a menu, an entry in one, a toolbar's group.

```swift
@State var name = ""

Button("Send") { name = "" }
    .isEnabled(!name.isEmpty)
```

## Turned off

`.isEnabled(false)` keeps an element in its place, dimmed as the platform dims it, and deaf to the user. Say it by
the condition itself:

```swift
struct Message: View {
    @State private var text = ""
    @State private var sending = false

    var body: some View {
        VStack {
            TextEditor($text).height(120)
            Button("Send", policy: .ignoreWhileRunning, action: send)
                .isEnabled(!text.isEmpty)
        }
        .spacing(8)
        .isEnabled(!sending)
    }

    private func send() async throws {
        sending = true
        defer { sending = false }
        try await Task.sleep(for: .seconds(1))
        text = ""
    }
}
```

On a layout it turns off everything inside, the bar's actions and the menu entries declared there too. A view
further in cannot turn itself on again. From a state, `.isEnabled($ready)`, it changes with no view built again.

A disabled element still takes the touch and does nothing with it. A view the touch should pass through says
`.ignoresInput(true)` ([VisualElement](VisualElement.md)). Say near a disabled button what is missing: it answers no
press, so it cannot explain itself.

## Where platforms differ

- On Windows a web view stays in use whatever the tree says.
- A disabled view's [context menu](../ContextMenu.md) opens dimmed on a Mac and the Web, and not at all elsewhere.

## Its members

Worn by: [Button](../Button.md) · [Canvas](../Canvas.md) · [Capsule](../Capsule.md) · [ColorPicker](../ColorPicker.md) · [DatePicker](../DatePicker.md) · [Ellipse](../Ellipse.md) · [Grid](../Grid.md) · [Image](../Image.md) · [ItemsView](../ItemsView.md) · [Layout](../Layout.md) · [Line](../Line.md) · [Map](../Map.md) · [Menu](../Menu.md) · [MenuItem](../MenuItem.md) · [MenuPicker](../MenuPicker.md) · [MenuToggle](../MenuToggle.md) · [Path](../Path.md) · [Picker](../Picker.md) · [Polygon](../Polygon.md) · [Polyline](../Polyline.md) · [ProgressBar](../ProgressBar.md) · [Rectangle](../Rectangle.md) · [SafeAreaInset](../SafeAreaInset.md) · [ScrollView](../ScrollView.md) · [SearchField](../SearchField.md) · [Separator](../Separator.md) · [Slider](../Slider.md) · [Spacer](../Spacer.md) · [Spinner](../Spinner.md) · [SplitView](../SplitView.md) · [Stack](../Stack.md) · [Stepper](../Stepper.md) · [Surface](../Surface.md) · [Text](../Text.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md) · [TimePicker](../TimePicker.md) · [Toggle](../Toggle.md) · [Toolbar](../Toolbar.md) · [ToolbarButton](../ToolbarButton.md) · [ToolbarGroup](../ToolbarGroup.md) · [ToolbarSearchField](../ToolbarSearchField.md) · [ToolbarToggle](../ToolbarToggle.md) · [WebView](../WebView.md) · [ZStack](../ZStack.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/EnabledElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `isEnabled` | `.isEnabled(_:)` | `Bool` | Whether the user's hand reaches it: one disabled shows so and takes no input. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
