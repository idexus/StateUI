<!-- Rendered by ControlDictionaryTests from the contracts and the verdicts each host's runs of its tests wrote under lib/StateUI/exports/marks: STATEUI_UPDATE_DOCS=1 swift test --filter ControlDictionaryTests writes it again. -->

# BorderElement

What an element draws of its own box: the shape its background, its outline and its cut follow, and the outline.

```swift
VStack {
    Text("Cheese")
    Text("Aged twelve months")
}
.padding(14)
.shape(.roundedRectangle(8))
.stroke(.lightGray)
.lineWidth(1)
```

Worn by: [Button](../Button.md) · [Grid](../Grid.md) · [MotionLayout](../MotionLayout.md) · [ScrollView](../ScrollView.md) · [SearchField](../SearchField.md) · [Spacer](../Spacer.md) · [SplitView](../SplitView.md) · [SplitWorkspace](../SplitWorkspace.md) · [Stack](../Stack.md) · [Surface](../Surface.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md) · [Toggle](../Toggle.md) · [ToolbarButton](../ToolbarButton.md) · [ToolbarGroup](../ToolbarGroup.md) · [ToolbarLabel](../ToolbarLabel.md) · [ToolbarToggle](../ToolbarToggle.md) · [ZStack](../ZStack.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/BorderElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `shape` | property | `BoxShape` | stateUI |
| `stroke` | property | `Brush` | stateUI |
| `lineWidth` | property | `Double` | stateUI |
