<!-- Rendered by ControlDictionaryTests from the contracts and the verdicts each host's runs of its tests wrote under lib/StateUI/exports/marks: STATEUI_UPDATE_DOCS=1 swift test --filter ControlDictionaryTests writes it again. -->

# IconElement

The picture an element shows beside or for its words: a button's, a toolbar label's, a menu entry's, a page's.

```swift
@State var shared = false

Button("Share") { shared = true }
    .icon(.platform(.share))
```

Worn by: [Button](../Button.md) · [Menu](../Menu.md) · [MenuItem](../MenuItem.md) · [MenuToggle](../MenuToggle.md) · [NavigationStack](../NavigationStack.md) · [Page](../Page.md) · [TabView](../TabView.md) · [Toggle](../Toggle.md) · [ToolbarButton](../ToolbarButton.md) · [ToolbarLabel](../ToolbarLabel.md) · [ToolbarToggle](../ToolbarToggle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/IconElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `icon` | property | `ImageSource` | adaptive |
