<!-- Rendered by ControlDictionaryTests from the contracts and the verdicts each host's runs of its tests wrote under lib/StateUI/exports/marks: STATEUI_UPDATE_DOCS=1 swift test --filter ControlDictionaryTests writes it again. -->

# TintElement

A control's one accent color.

```swift
@State var on = true

Switch($on)
    .tint(.green)
```

Worn by: [CheckBox](../CheckBox.md) · [Picker](../Picker.md) · [ProgressBar](../ProgressBar.md) · [Slider](../Slider.md) · [Spinner](../Spinner.md) · [Switch](../Switch.md) · [Toggle](../Toggle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/TintElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `tint` | property | `Color` | adaptive |
