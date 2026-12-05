<!-- Rendered by ControlDictionaryTests from the contracts and the verdicts each host's runs of its tests wrote under lib/StateUI/exports/marks: STATEUI_UPDATE_DOCS=1 swift test --filter ControlDictionaryTests writes it again. -->

# KeyboardElement

An element that can hold the keyboard - a control taking the focus, or a layout holding the view that does - and so hear the keys it takes.

```swift
@State var row = 0

VStack {
    Text("Row \(row)")
}
.onKeyPressed([.upArrow, .downArrow]) { press in
    row += press.key == .upArrow ? -1 : 1
}
```

Worn by: [Button](../Button.md) · [CheckBox](../CheckBox.md) · [ColorPicker](../ColorPicker.md) · [DatePicker](../DatePicker.md) · [Grid](../Grid.md) · [ItemsView](../ItemsView.md) · [Link](../Link.md) · [MotionLayout](../MotionLayout.md) · [Picker](../Picker.md) · [ScrollView](../ScrollView.md) · [SearchField](../SearchField.md) · [Slider](../Slider.md) · [SplitDivider](../SplitDivider.md) · [SplitView](../SplitView.md) · [SplitWorkspace](../SplitWorkspace.md) · [Stack](../Stack.md) · [Stepper](../Stepper.md) · [Switch](../Switch.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md) · [TimePicker](../TimePicker.md) · [Toggle](../Toggle.md) · [WebView](../WebView.md) · [ZStack](../ZStack.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/KeyboardElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `keyPressed` | event | `(Key, KeyModifiers)` | native |
| `keysTaken` | property | `[Key]` | structure |
