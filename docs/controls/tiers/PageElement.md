<!-- Rendered by ControlDictionaryTests from the contracts and the verdicts each host's runs of its tests wrote under lib/StateUI/exports/marks: STATEUI_UPDATE_DOCS=1 swift test --filter ControlDictionaryTests writes it again. -->

# PageElement

What a page shows about itself - a title and a picture where another container presents it as an item, and what it stands on - the links its window is given and whether that window may close. A page and an arrangement that can be presented as an item say them under the same keys, so both wear this tier, and it wears what they stand on, their picture, the links and the close request: an arrangement's background is the ground of its pages that say none.

```swift
@State var path: [String] = []

NavigationStack($path) {
    Text("General")
} destination: { section in
    Text(section)
}
.pageTitle("Settings")
.pageIcon("settings.png")
```

Wears: [BackgroundElement](BackgroundElement.md) · [IconElement](IconElement.md) · [OpenedLinkElement](OpenedLinkElement.md) · [WindowCloseElement](WindowCloseElement.md)

Worn by: [NavigationStack](../NavigationStack.md) · [Page](../Page.md) · [TabView](../TabView.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/PageElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `title` | property | `String` | native |
