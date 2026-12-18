<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# KeyboardElement

An element that can hold the keyboard - a control taking the focus, or a layout or an arrangement holding the view that does - and so hear the keys it takes.

```swift
@State var row = 0

VStack {
    Text("Row \(row)")
}
.onKeyPressed([.upArrow, .downArrow]) { press in
    row += press.key == .upArrow ? -1 : 1
}
```

Worn by: [Button](../Button.md) · [ColorPicker](../ColorPicker.md) · [DatePicker](../DatePicker.md) · [Grid](../Grid.md) · [ItemsView](../ItemsView.md) · [Layout](../Layout.md) · [NavigationStack](../NavigationStack.md) · [Picker](../Picker.md) · [ScrollView](../ScrollView.md) · [SearchField](../SearchField.md) · [SidebarView](../SidebarView.md) · [Slider](../Slider.md) · [SplitDivider](../SplitDivider.md) · [SplitView](../SplitView.md) · [Stack](../Stack.md) · [Stepper](../Stepper.md) · [TabView](../TabView.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md) · [TimePicker](../TimePicker.md) · [Toggle](../Toggle.md) · [WebView](../WebView.md) · [ZStack](../ZStack.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/KeyboardElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `keyPressed` | event | `(Key, KeyModifiers)` | native |
| `keysTaken` | property | `[Key]` | structure |
