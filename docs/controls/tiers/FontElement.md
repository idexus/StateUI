<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# FontElement

The font text is drawn in: its step of the platform's type ramp, its family, its size, its weight and slant, and whether it follows the user's text-size setting.

```swift
Text("Total")
    .font(.size(20).weight(.bold))
```

Worn by: [Button](../Button.md) · [DatePicker](../DatePicker.md) · [Picker](../Picker.md) · [SearchField](../SearchField.md) · [Text](../Text.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md) · [TextSpan](../TextSpan.md) · [TimePicker](../TimePicker.md) · [Toggle](../Toggle.md) · [ToolbarButton](../ToolbarButton.md) · [ToolbarLabel](../ToolbarLabel.md) · [ToolbarToggle](../ToolbarToggle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/FontElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `fontAttributes` | property | `FontAttributes` | native |
| `fontWeight` | property | `FontWeight` | native |
| `textRole` | property | `TextRole` | native |
| `isFontAutoScalingEnabled` | property | `Bool` | adaptive |
| `fontFamily` | property | `FontFamily` | native |
| `fontSize` | property | `Double` | native |
