<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# ChoiceElement

What one value chosen out of a list holds and reports: a picker's, and a picker's options in a menu.

```swift
@State var size = "M"

Picker(["S", "M", "L"], selection: $size) { Label($0, icon: .home) }
    .onSelectionChanged { print("Size \(size)") }
```

Worn by: [MenuPicker](../MenuPicker.md) · [Picker](../Picker.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/ChoiceElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `icons` | property | `[ImageSource?]` | adaptive |
| `options` | property | `[String]` | structure |
| `selectedIndex` | property | `Int` | native |
| `onSelectionChanged` (`selectedIndexChanged`) | event | `Int` | native |
