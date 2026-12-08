<!-- Rendered by ControlDictionaryTests from the contracts and the verdicts each host's runs of its tests wrote under lib/StateUI/exports/marks: STATEUI_UPDATE_DOCS=1 swift test --filter ControlDictionaryTests writes it again. -->

# ChoiceElement

What one value chosen out of a list holds and reports: a picker's, and a picker's options in a menu.

```swift
@State var size = "M"

Picker(["S", "M", "L"], selection: $size)
    .onSelectionChanged { print("Size \(size)") }
```

Worn by: [MenuPicker](../MenuPicker.md) · [Picker](../Picker.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/ChoiceElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `options` | property | `[String]` | structure |
| `selectedIndex` | property | `Int` | native |
| `onSelectionChanged` (`selectedIndexChanged`) | event | `Int` | native |
