<!-- Rendered by ControlDictionaryTests from the contracts and the verdicts each host's runs of its tests wrote under lib/StateUI/exports/marks: STATEUI_UPDATE_DOCS=1 swift test --filter ControlDictionaryTests writes it again. -->

# TextFieldElement

What a field of one line holds beside its words, a text field and a search field alike: the button that empties it.

```swift
@State var password = ""
@State var hidden = true

TextField($password)
    .isPassword($hidden)
    .showsClearButton(false)
```

Worn by: [SearchField](../SearchField.md) · [TextField](../TextField.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/TextFieldElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `showsClearButton` | property | `Bool` | adaptive |
