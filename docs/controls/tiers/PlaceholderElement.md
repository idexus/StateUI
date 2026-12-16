<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# PlaceholderElement

The words an element shows while it holds nothing: a field while it is empty, a picker while nothing is selected.

```swift
@State var city = ""

TextField($city)
    .placeholder("City")
```

Worn by: [Picker](../Picker.md) · [SearchField](../SearchField.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md) · [ToolbarSearchField](../ToolbarSearchField.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/PlaceholderElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `placeholder` | property | `String` | native |
