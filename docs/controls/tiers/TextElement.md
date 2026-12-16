<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# TextElement

The words an element shows: a control's caption, a text's or a field's words, a menu's caption and its items', a bar's label.

```swift
@State var count = 0

Button("Clicked \(count) times") { count += 1 }
```

Worn by: [Button](../Button.md) · [MapMarker](../MapMarker.md) · [Menu](../Menu.md) · [MenuHeading](../MenuHeading.md) · [MenuItem](../MenuItem.md) · [MenuToggle](../MenuToggle.md) · [SearchField](../SearchField.md) · [Text](../Text.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md) · [TextSpan](../TextSpan.md) · [Toggle](../Toggle.md) · [ToolbarButton](../ToolbarButton.md) · [ToolbarLabel](../ToolbarLabel.md) · [ToolbarSearchField](../ToolbarSearchField.md) · [ToolbarToggle](../ToolbarToggle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/TextElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `text` | property | `String` | native |
