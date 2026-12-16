<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# PaddingElement

The space kept inside an element, around what it holds.

```swift
@State var saved = false

Button("Save") { saved = true }
    .padding(horizontal: 18, vertical: 10)
```

Worn by: [Button](../Button.md) · [Grid](../Grid.md) · [ScrollView](../ScrollView.md) · [SplitView](../SplitView.md) · [Stack](../Stack.md) · [Text](../Text.md) · [Toggle](../Toggle.md) · [ToolbarButton](../ToolbarButton.md) · [ToolbarGroup](../ToolbarGroup.md) · [ToolbarLabel](../ToolbarLabel.md) · [ToolbarToggle](../ToolbarToggle.md) · [ZStack](../ZStack.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/PaddingElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `padding` | property | `Insets` | native |
